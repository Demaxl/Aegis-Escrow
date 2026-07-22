from django.contrib import admin

from .models import Dispute, Message


class MessageInline(admin.TabularInline):
    model = Message
    extra = 0
    readonly_fields = ('sender_wallet', 'body', 'created_at')


@admin.register(Dispute)
class DisputeAdmin(admin.ModelAdmin):
    list_display = ('id', 'escrow_id', 'status', 'raised_by', 'assigned_arbitrator', 'created_at')
    list_filter = ('status',)
    search_fields = ('escrow_id', 'buyer_address', 'seller_address', 'raised_by')
    readonly_fields = ('created_at', 'updated_at')
    inlines = [MessageInline]


@admin.register(Message)
class MessageAdmin(admin.ModelAdmin):
    list_display = ('id', 'dispute', 'sender_wallet', 'created_at')
    search_fields = ('sender_wallet', 'body')
    readonly_fields = ('created_at',)
