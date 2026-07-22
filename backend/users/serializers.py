from rest_framework import serializers

from .models import User


class NonceRequestSerializer(serializers.Serializer):
    wallet_address = serializers.CharField(max_length=42)


class NonceResponseSerializer(serializers.Serializer):
    nonce = serializers.CharField()
    issued_at = serializers.DateTimeField()
    expires_at = serializers.DateTimeField()
    domain = serializers.CharField()
    uri = serializers.CharField()
    statement = serializers.CharField()
    version = serializers.CharField()
    chain_id = serializers.IntegerField()


class VerifySerializer(serializers.Serializer):
    message = serializers.CharField()
    signature = serializers.CharField()


class UserSerializer(serializers.ModelSerializer):
    class Meta:
        model = User
        fields = ('wallet_address', 'role', 'created_at')
        read_only_fields = fields


class WalletAddressSerializer(serializers.Serializer):
    wallet_address = serializers.CharField(max_length=42)
