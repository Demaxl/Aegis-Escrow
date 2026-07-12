from django.conf import settings
from rest_framework import status
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework_simplejwt.tokens import RefreshToken

from .serializers import (
    NonceRequestSerializer,
    NonceResponseSerializer,
    UserSerializer,
    VerifySerializer,
)
from .siwe_auth import SiweAuthError, create_nonce, verify_message


class NonceView(APIView):
    """Issues a single-use nonce for a wallet to build its SIWE message."""

    permission_classes = [AllowAny]
    authentication_classes = []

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
