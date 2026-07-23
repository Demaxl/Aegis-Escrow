from django.conf import settings
from rest_framework import status
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.throttling import AnonRateThrottle, SimpleRateThrottle
from rest_framework.views import APIView
from rest_framework_simplejwt.tokens import RefreshToken

from .managers import normalize_wallet_address
from .models import User
from .permissions import IsAdmin
from .serializers import (
    NonceRequestSerializer,
    NonceResponseSerializer,
    UserSerializer,
    VerifySerializer,
    WalletAddressSerializer,
)
from .siwe_auth import SiweAuthError, create_nonce, verify_message


class SiweRateThrottle(SimpleRateThrottle):
    """Strict per-IP throttle for SIWE nonce/verify endpoints."""

    scope = 'siwe'

    def get_cache_key(self, request, view):
        return self.cache_format % {
            'scope': self.scope,
            'ident': self.get_ident(request),
        }


class NonceView(APIView):
    """Issues a single-use nonce for a wallet to build its SIWE message."""

    permission_classes = [AllowAny]
    authentication_classes = []
    throttle_classes = [AnonRateThrottle, SiweRateThrottle]

    def post(self, request):
        serializer = NonceRequestSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        try:
            nonce = create_nonce(serializer.validated_data['wallet_address'])
        except SiweAuthError as exc:
            return Response({'detail': str(exc)}, status=status.HTTP_400_BAD_REQUEST)

        payload = NonceResponseSerializer({
            'nonce': nonce.nonce,
            'issued_at': nonce.issued_at,
            'expires_at': nonce.expires_at,
            'domain': settings.SIWE_DOMAIN,
            'uri': settings.SIWE_URI,
            'statement': settings.SIWE_STATEMENT,
            'version': '1',
            'chain_id': settings.SIWE_CHAIN_ID,
        })
        return Response(payload.data)


class VerifyView(APIView):
    """Verifies a signed SIWE message and returns a JWT access/refresh pair."""

    permission_classes = [AllowAny]
    authentication_classes = []
    throttle_classes = [AnonRateThrottle, SiweRateThrottle]

    def post(self, request):
        serializer = VerifySerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        try:
            user = verify_message(
                serializer.validated_data['message'],
                serializer.validated_data['signature'],
            )
        except SiweAuthError as exc:
            return Response({'detail': str(exc)}, status=status.HTTP_400_BAD_REQUEST)

        refresh = RefreshToken.for_user(user)
        return Response({
            'access': str(refresh.access_token),
            'refresh': str(refresh),
            'user': UserSerializer(user).data,
        })


class MeView(APIView):
    """Returns the currently authenticated user."""

    permission_classes = [IsAuthenticated]

    def get(self, request):
        return Response(UserSerializer(request.user).data)


class AdminArbitratorUpsertView(APIView):
    """List arbitrators, or create/upgrade a backend user to the arbitrator role."""

    permission_classes = [IsAuthenticated, IsAdmin]

    def get(self, request):
        arbitrators = User.objects.filter(role=User.Role.ARBITRATOR)
        return Response(UserSerializer(arbitrators, many=True).data)

    def post(self, request):
        serializer = WalletAddressSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        try:
            address = normalize_wallet_address(serializer.validated_data['wallet_address'])
        except ValueError as exc:
            return Response({'detail': str(exc)}, status=status.HTTP_400_BAD_REQUEST)

        user, created = User.objects.get_or_create(wallet_address=address)
        if user.role != User.Role.ADMIN:
            user.role = User.Role.ARBITRATOR
            user.save(update_fields=['role', 'updated_at'])

        return Response(
            UserSerializer(user).data,
            status=status.HTTP_201_CREATED if created else status.HTTP_200_OK,
        )


class AdminArbitratorDestroyView(APIView):
    """Demote an arbitrator backend user back to the default user role."""

    permission_classes = [IsAuthenticated, IsAdmin]

    def delete(self, request, wallet_address: str):
        try:
            address = normalize_wallet_address(wallet_address)
        except ValueError as exc:
            return Response({'detail': str(exc)}, status=status.HTTP_400_BAD_REQUEST)

        try:
            user = User.objects.get(wallet_address=address)
        except User.DoesNotExist:
            return Response(status=status.HTTP_204_NO_CONTENT)

        if user.role == User.Role.ARBITRATOR:
            user.role = User.Role.USER
            user.save(update_fields=['role', 'updated_at'])

        return Response(status=status.HTTP_204_NO_CONTENT)
