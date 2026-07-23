from django.db.models import Q
from rest_framework import status
from rest_framework.exceptions import NotFound, PermissionDenied
from rest_framework.generics import ListAPIView
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.throttling import UserRateThrottle
from rest_framework.views import APIView

from users.models import User

from .models import Dispute, Message
from .permissions import IsAdmin, IsArbitrator, IsDisputeParticipant
from .serializers import (
    DisputeAssignSerializer,
    DisputeCreateSerializer,
    DisputeSerializer,
    DisputeUpdateSerializer,
    MessageSerializer,
)
from .services import broadcast_dispute_event


class DisputeWriteRateThrottle(UserRateThrottle):
    """Per-user throttle for dispute create/claim writes."""

    scope = 'dispute_write'


def _get_dispute_or_404(pk: int) -> Dispute:
    try:
        return Dispute.objects.select_related('assigned_arbitrator').get(pk=pk)
    except Dispute.DoesNotExist as exc:
        raise NotFound('Dispute not found.') from exc


def _visible_disputes_for(user):
    if user.role == User.Role.ADMIN:
        return Dispute.objects.all()
    if user.role in {User.Role.ARBITRATOR, User.Role.ADMIN}:
        return Dispute.objects.filter(
            Q(assigned_arbitrator=user)
            | Q(status=Dispute.Status.OPEN)
            | Q(buyer_address=user.wallet_address)
            | Q(seller_address=user.wallet_address)
            | Q(raised_by=user.wallet_address)
        ).distinct()
    return Dispute.objects.filter(
        Q(buyer_address=user.wallet_address)
        | Q(seller_address=user.wallet_address)
        | Q(raised_by=user.wallet_address)
    )


class DisputeListCreateView(APIView):
    permission_classes = [IsAuthenticated]
    throttle_classes = [UserRateThrottle]

    def get_throttles(self):
        if self.request.method == 'POST':
            return [UserRateThrottle(), DisputeWriteRateThrottle()]
        return [UserRateThrottle()]

    def get(self, request):
        qs = _visible_disputes_for(request.user).select_related('assigned_arbitrator')
        escrow_id = request.query_params.get('escrow_id')
        dispute_status = request.query_params.get('status')
        mine = request.query_params.get('mine')

        if escrow_id is not None:
            qs = qs.filter(escrow_id=escrow_id)
        if dispute_status is not None:
            qs = qs.filter(status=dispute_status)
        if mine == 'true':
            wallet = request.user.wallet_address
            qs = qs.filter(
                Q(buyer_address=wallet)
                | Q(seller_address=wallet)
                | Q(assigned_arbitrator=request.user)
            )

        serializer = DisputeSerializer(qs, many=True)
        return Response(serializer.data)

    def post(self, request):
        serializer = DisputeCreateSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data

        if request.user.wallet_address not in {data['buyer_address'], data['seller_address']}:
            raise PermissionDenied('Only escrow participants can register a dispute.')

        dispute, created = Dispute.objects.get_or_create(
            escrow_id=data['escrow_id'],
            defaults={
                'buyer_address': data['buyer_address'],
                'seller_address': data['seller_address'],
                'raised_by': data['raised_by'],
                'tx_hash': data.get('tx_hash', ''),
            },
        )
        if created:
            broadcast_dispute_event(dispute, 'dispute.opened')
        return Response(
            DisputeSerializer(dispute).data,
            status=status.HTTP_201_CREATED if created else status.HTTP_200_OK,
        )


class DisputeDetailView(APIView):
    permission_classes = [IsAuthenticated, IsDisputeParticipant]

    def get(self, request, pk):
        dispute = _get_dispute_or_404(pk)
        self.check_object_permissions(request, dispute)
        return Response(DisputeSerializer(dispute).data)

    def patch(self, request, pk):
        dispute = _get_dispute_or_404(pk)
        self.check_object_permissions(request, dispute)
        if request.user.role not in {User.Role.ARBITRATOR, User.Role.ADMIN}:
            raise PermissionDenied('Only arbitrators can update dispute resolution metadata.')

        serializer = DisputeUpdateSerializer(dispute, data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        serializer.save()
        dispute.refresh_from_db()
        broadcast_dispute_event(dispute, 'dispute.resolved')
        return Response(DisputeSerializer(dispute).data)


class DisputeClaimView(APIView):
    permission_classes = [IsAuthenticated, IsArbitrator]
    throttle_classes = [UserRateThrottle, DisputeWriteRateThrottle]

    def post(self, request, pk):
        dispute = _get_dispute_or_404(pk)
        if dispute.status != Dispute.Status.OPEN:
            return Response({'detail': 'Dispute is not open for claiming.'}, status=status.HTTP_400_BAD_REQUEST)
        if dispute.assigned_arbitrator_id:
            return Response({'detail': 'Dispute is already assigned.'}, status=status.HTTP_400_BAD_REQUEST)

        dispute.assigned_arbitrator = request.user
        dispute.status = Dispute.Status.ASSIGNED
        dispute.save(update_fields=['assigned_arbitrator', 'status', 'updated_at'])
        broadcast_dispute_event(dispute, 'dispute.assigned')
        return Response(DisputeSerializer(dispute).data)


class DisputeAssignView(APIView):
    permission_classes = [IsAuthenticated, IsAdmin]

    def post(self, request, pk):
        dispute = _get_dispute_or_404(pk)
        serializer = DisputeAssignSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        arbitrator = User.objects.get(wallet_address=serializer.validated_data['arbitrator_wallet'])
        dispute.assigned_arbitrator = arbitrator
        if dispute.status == Dispute.Status.OPEN:
            dispute.status = Dispute.Status.ASSIGNED
        dispute.save(update_fields=['assigned_arbitrator', 'status', 'updated_at'])
        broadcast_dispute_event(dispute, 'dispute.assigned')
        return Response(DisputeSerializer(dispute).data)


class ArbitratorDisputeListView(APIView):
    permission_classes = [IsAuthenticated, IsArbitrator]

    def get(self, request):
        qs = Dispute.objects.filter(
            Q(status=Dispute.Status.OPEN)
            | Q(assigned_arbitrator=request.user)
        ).select_related('assigned_arbitrator').distinct()
        return Response(DisputeSerializer(qs, many=True).data)


class DisputeMessageListView(ListAPIView):
    permission_classes = [IsAuthenticated, IsDisputeParticipant]
    serializer_class = MessageSerializer
    throttle_classes = [UserRateThrottle]

    def get_queryset(self):
        dispute = _get_dispute_or_404(self.kwargs['pk'])
        self.check_object_permissions(self.request, dispute)
        return Message.objects.filter(dispute=dispute)
