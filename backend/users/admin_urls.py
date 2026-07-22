from django.urls import path

from . import views

urlpatterns = [
    path('admin/arbitrators/', views.AdminArbitratorUpsertView.as_view(), name='admin-arbitrator-upsert'),
    path(
        'admin/arbitrators/<str:wallet_address>/',
        views.AdminArbitratorDestroyView.as_view(),
        name='admin-arbitrator-destroy',
    ),
]
