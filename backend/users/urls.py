from django.urls import path
from rest_framework_simplejwt.views import TokenRefreshView

from . import views

urlpatterns = [
    path('nonce/', views.NonceView.as_view(), name='auth-nonce'),
    path('verify/', views.VerifyView.as_view(), name='auth-verify'),
    path('refresh/', TokenRefreshView.as_view(), name='auth-refresh'),
    path('me/', views.MeView.as_view(), name='auth-me'),
]
