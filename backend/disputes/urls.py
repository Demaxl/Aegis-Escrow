from django.urls import path

from .views import (
    ArbitratorDisputeListView,
    DisputeAssignView,
    DisputeClaimView,
    DisputeDetailView,
    DisputeListCreateView,
    DisputeMessageListView,
)

urlpatterns = [
    path('disputes/', DisputeListCreateView.as_view(), name='dispute-list-create'),
    path('disputes/<int:pk>/', DisputeDetailView.as_view(), name='dispute-detail'),
    path('disputes/<int:pk>/claim/', DisputeClaimView.as_view(), name='dispute-claim'),
    path('disputes/<int:pk>/assign/', DisputeAssignView.as_view(), name='dispute-assign'),
    path('disputes/<int:pk>/messages/', DisputeMessageListView.as_view(), name='dispute-messages'),
    path('arbitrator/disputes/', ArbitratorDisputeListView.as_view(), name='arbitrator-disputes'),
]
