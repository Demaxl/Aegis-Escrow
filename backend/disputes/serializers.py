from rest_framework import serializers

from users.managers import normalize_wallet_address
from users.models import User
from users.serializers import UserSerializer

from .models import Dispute, Message


class DisputeCreateSerializer(serializers.Serializer):
    escrow_id = serializers.IntegerField(min_value=1)
    buyer_address = serializers.CharField(max_length=42)
    seller_address = serializers.CharField(max_length=42)
    raised_by = serializers.CharField(max_length=42)
    tx_hash = serializers.CharField(max_length=66, required=False, allow_blank=True, default='')

    def validate(self, attrs):
        buyer = normalize_wallet_address(attrs['buyer_address'])
        seller = normalize_wallet_address(attrs['seller_address'])
        raised_by = normalize_wallet_address(attrs['raised_by'])
        if raised_by not in {buyer, seller}:
            raise serializers.ValidationError({'raised_by': 'Must be the buyer or seller wallet.'})
        attrs['buyer_address'] = buyer
        attrs['seller_address'] = seller
        attrs['raised_by'] = raised_by
        return attrs


class DisputeUpdateSerializer(serializers.ModelSerializer):
    class Meta:
        model = Dispute
        fields = ('status', 'resolution', 'split_bps')

    def validate_status(self, value):
        if value not in {Dispute.Status.RESOLVED, Dispute.Status.CLOSED}:
            raise serializers.ValidationError('Only resolved or closed status updates are allowed.')
        return value


class DisputeAssignSerializer(serializers.Serializer):
    arbitrator_wallet = serializers.CharField(max_length=42)

    def validate_arbitrator_wallet(self, value):
        wallet = normalize_wallet_address(value)
        try:
            user = User.objects.get(wallet_address=wallet)
        except User.DoesNotExist as exc:
            raise serializers.ValidationError('Arbitrator user not found.') from exc
        if user.role not in {User.Role.ARBITRATOR, User.Role.ADMIN}:
            raise serializers.ValidationError('User is not an arbitrator.')
        return wallet


class DisputeSerializer(serializers.ModelSerializer):
    assigned_arbitrator = UserSerializer(read_only=True)

    class Meta:
        model = Dispute
        fields = (
            'id',
            'escrow_id',
            'buyer_address',
            'seller_address',
            'raised_by',
            'assigned_arbitrator',
            'status',
            'resolution',
            'split_bps',
            'tx_hash',
            'created_at',
            'updated_at',
        )
        read_only_fields = fields


class MessageSerializer(serializers.ModelSerializer):
    class Meta:
        model = Message
        fields = ('id', 'dispute_id', 'sender_wallet', 'body', 'created_at')
        read_only_fields = fields
