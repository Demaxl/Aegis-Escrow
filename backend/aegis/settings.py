import os
from datetime import timedelta
from pathlib import Path

import environ
from django.core.exceptions import ImproperlyConfigured

BASE_DIR = Path(__file__).resolve().parent.parent

env = environ.Env(
    DEBUG=(bool, False),
)
environ.Env.read_env(os.path.join(BASE_DIR.parent, '.env'))

_INSECURE_SECRET_KEY = 'dev-insecure-secret-key'
SECRET_KEY = env('DJANGO_SECRET_KEY', default=_INSECURE_SECRET_KEY)
DEBUG = env.bool('DJANGO_DEBUG', default=True)
ALLOWED_HOSTS = env.list('DJANGO_ALLOWED_HOSTS', default=['*'])

if not DEBUG:
    if SECRET_KEY == _INSECURE_SECRET_KEY or not SECRET_KEY:
        raise ImproperlyConfigured(
            'DJANGO_SECRET_KEY must be set to a non-default value when DJANGO_DEBUG=False.'
        )
    if not ALLOWED_HOSTS or '*' in ALLOWED_HOSTS:
        raise ImproperlyConfigured(
            'DJANGO_ALLOWED_HOSTS must be an explicit host list when DJANGO_DEBUG=False.'
        )

INSTALLED_APPS = [
    'daphne',
    'django.contrib.admin',
    'django.contrib.auth',
    'django.contrib.contenttypes',
    'django.contrib.sessions',
    'django.contrib.messages',
    'django.contrib.staticfiles',
    'rest_framework',
    'corsheaders',
    'channels',
    'core',
    'users',
    'disputes',
]

MIDDLEWARE = [
    'django.middleware.security.SecurityMiddleware',
    'whitenoise.middleware.WhiteNoiseMiddleware',
    'corsheaders.middleware.CorsMiddleware',
    'django.contrib.sessions.middleware.SessionMiddleware',
    'django.middleware.common.CommonMiddleware',
    'django.middleware.csrf.CsrfViewMiddleware',
    'django.contrib.auth.middleware.AuthenticationMiddleware',
    'django.contrib.messages.middleware.MessageMiddleware',
    'django.middleware.clickjacking.XFrameOptionsMiddleware',
]

ROOT_URLCONF = 'aegis.urls'

TEMPLATES = [
    {
        'BACKEND': 'django.template.backends.django.DjangoTemplates',
        'DIRS': [],
        'APP_DIRS': True,
        'OPTIONS': {
            'context_processors': [
                'django.template.context_processors.request',
                'django.contrib.auth.context_processors.auth',
                'django.contrib.messages.context_processors.messages',
            ],
        },
    },
]

WSGI_APPLICATION = 'aegis.wsgi.application'
ASGI_APPLICATION = 'aegis.asgi.application'

DATABASES = {
    'default': env.db(
        'DATABASE_URL',
        default='postgresql://aegis:aegis_dev_password@localhost:5432/aegis',
    )
}

AUTH_USER_MODEL = 'users.User'

AUTH_PASSWORD_VALIDATORS = [
    {'NAME': 'django.contrib.auth.password_validation.UserAttributeSimilarityValidator'},
    {'NAME': 'django.contrib.auth.password_validation.MinimumLengthValidator'},
    {'NAME': 'django.contrib.auth.password_validation.CommonPasswordValidator'},
    {'NAME': 'django.contrib.auth.password_validation.NumericPasswordValidator'},
]

LANGUAGE_CODE = 'en-us'
TIME_ZONE = 'UTC'
USE_I18N = True
USE_TZ = True

STATIC_URL = 'static/'
STATIC_ROOT = BASE_DIR / 'staticfiles'

if DEBUG:
    # Serve static files straight from the app/finders so admin assets work
    # under Daphne without needing `collectstatic` during development.
    WHITENOISE_USE_FINDERS = True
    WHITENOISE_AUTOREFRESH = True
else:
    STORAGES = {
        'default': {
            'BACKEND': 'django.core.files.storage.FileSystemStorage',
        },
        'staticfiles': {
            'BACKEND': 'whitenoise.storage.CompressedManifestStaticFilesStorage',
        },
    }

DEFAULT_AUTO_FIELD = 'django.db.models.BigAutoField'

# When REDIS_URL is set (local docker, or a managed Redis in production) use the
# Redis channel layer, which is required to scale WebSockets across processes.
# When it is unset (e.g. a single free-tier instance) fall back to the in-memory
# layer so dispute chat still works without provisioning a Redis service.
_REDIS_URL = env('REDIS_URL', default='')
if _REDIS_URL:
    CHANNEL_LAYERS = {
        'default': {
            'BACKEND': 'channels_redis.core.RedisChannelLayer',
            'CONFIG': {
                # `socket_timeout=None` prevents redis-py 8.x's default 5s read
                # timeout from aborting the channel layer's blocking BZPOPMIN,
                # which otherwise tears down idle WebSocket consumers every ~5s.
                'hosts': [
                    {
                        'address': _REDIS_URL,
                        'socket_timeout': None,
                    }
                ],
            },
        },
    }
else:
    CHANNEL_LAYERS = {
        'default': {
            'BACKEND': 'channels.layers.InMemoryChannelLayer',
        },
    }

REST_FRAMEWORK = {
    'DEFAULT_AUTHENTICATION_CLASSES': [
        'rest_framework_simplejwt.authentication.JWTAuthentication',
    ],
    'DEFAULT_PERMISSION_CLASSES': [
        'rest_framework.permissions.IsAuthenticated',
    ],
    'DEFAULT_RENDERER_CLASSES': [
        'rest_framework.renderers.JSONRenderer',
    ],
    'DEFAULT_PAGINATION_CLASS': 'rest_framework.pagination.PageNumberPagination',
    'PAGE_SIZE': 20,
    'DEFAULT_THROTTLE_CLASSES': [
        'rest_framework.throttling.AnonRateThrottle',
        'rest_framework.throttling.UserRateThrottle',
    ],
    'DEFAULT_THROTTLE_RATES': {
        'anon': env('DRF_THROTTLE_ANON', default='60/min'),
        'user': env('DRF_THROTTLE_USER', default='120/min'),
        'siwe': env('DRF_THROTTLE_SIWE', default='20/min'),
        'dispute_write': env('DRF_THROTTLE_DISPUTE_WRITE', default='30/min'),
    },
}

SIMPLE_JWT = {
    'ACCESS_TOKEN_LIFETIME': timedelta(minutes=env.int('JWT_ACCESS_TTL_MINUTES', default=30)),
    'REFRESH_TOKEN_LIFETIME': timedelta(days=env.int('JWT_REFRESH_TTL_DAYS', default=7)),
    'USER_ID_FIELD': 'id',
    'USER_ID_CLAIM': 'user_id',
}

# Sign-In With Ethereum (EIP-4361) configuration.
SIWE_DOMAIN = env('SIWE_DOMAIN', default='localhost:3000')
SIWE_URI = env('SIWE_URI', default='http://localhost:3000')
SIWE_STATEMENT = env(
    'SIWE_STATEMENT',
    default='Sign in to Aegis Escrow. This request will not trigger a blockchain transaction or cost any gas.',
)
SIWE_NONCE_TTL_SECONDS = env.int('SIWE_NONCE_TTL_SECONDS', default=300)

SIWE_CHAIN_ID = env.int(
    'SIWE_CHAIN_ID',
    default=env.int('NUXT_PUBLIC_CHAIN_ID', default=31337),
)

# Wallets that receive backend ADMIN role on SIWE login / admin API checks.
# Defaults to the local anvil deploy account (matches DEPLOYER_ADDRESS).
ADMIN_WALLET_ADDRESSES = env.list(
    'ADMIN_WALLET_ADDRESSES',
    default=[
        env(
            'DEPLOYER_ADDRESS',
            default='0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266',
        )
    ],
)

CORS_ALLOWED_ORIGINS = env.list(
    'CORS_ALLOWED_ORIGINS',
    default=['http://localhost:3000', 'http://127.0.0.1:3000'],
)

CSRF_TRUSTED_ORIGINS = env.list(
    'CSRF_TRUSTED_ORIGINS',
    default=['http://localhost:3000', 'http://127.0.0.1:3000'],
)

# Production HTTPS / browser hardening (enabled when DEBUG=False).
if not DEBUG:
    SECURE_SSL_REDIRECT = env.bool('SECURE_SSL_REDIRECT', default=True)
    SECURE_HSTS_SECONDS = env.int('SECURE_HSTS_SECONDS', default=31536000)
    SECURE_HSTS_INCLUDE_SUBDOMAINS = env.bool('SECURE_HSTS_INCLUDE_SUBDOMAINS', default=True)
    SECURE_HSTS_PRELOAD = env.bool('SECURE_HSTS_PRELOAD', default=False)
    SECURE_CONTENT_TYPE_NOSNIFF = True
    SECURE_REFERRER_POLICY = env('SECURE_REFERRER_POLICY', default='same-origin')
    SESSION_COOKIE_SECURE = True
    CSRF_COOKIE_SECURE = True
    X_FRAME_OPTIONS = 'DENY'
    if env.bool('SECURE_PROXY_SSL_HEADER', default=True):
        SECURE_PROXY_SSL_HEADER = ('HTTP_X_FORWARDED_PROTO', 'https')
