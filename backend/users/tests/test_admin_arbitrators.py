import pytest
from django.urls import reverse
from eth_account import Account
from rest_framework.test import APIClient
from rest_framework_simplejwt.tokens import RefreshToken

from users.models import User

pytestmark = pytest.mark.django_db


def _auth(api: APIClient, address: str, role=User.Role.USER) -> APIClient:
    user, _ = User.objects.get_or_create(wallet_address=address, defaults={'role': role})
    if user.role != role:
        user.role = role
        user.save(update_fields=['role'])
    api.credentials(HTTP_AUTHORIZATION=f'Bearer {RefreshToken.for_user(user).access_token}')
    return api


@pytest.fixture
def api():
    return APIClient()


@pytest.fixture
def admin_api(api, settings):
    account = Account.create()
    settings.ADMIN_WALLET_ADDRESSES = [account.address]
    return _auth(api, account.address, role=User.Role.USER)


@pytest.fixture
def plain_api(api):
    account = Account.create()
    return _auth(api, account.address, role=User.Role.USER)


def test_admin_can_list_arbitrators(admin_api):
    arbitrator = Account.create().address
    User.objects.create_user(wallet_address=arbitrator, role=User.Role.ARBITRATOR)
    User.objects.create_user(wallet_address=Account.create().address, role=User.Role.USER)
    User.objects.create_user(wallet_address=Account.create().address, role=User.Role.ADMIN)

    response = admin_api.get(reverse('admin-arbitrator-upsert'))

    assert response.status_code == 200, response.data
    addresses = {row['wallet_address'].lower() for row in response.data}
    assert addresses == {arbitrator.lower()}
    assert all(row['role'] == User.Role.ARBITRATOR for row in response.data)


def test_non_admin_cannot_list_arbitrators(plain_api):
    assert plain_api.get(reverse('admin-arbitrator-upsert')).status_code == 403


def test_admin_can_upsert_arbitrator_user(admin_api):
    target = Account.create().address
    response = admin_api.post(
        reverse('admin-arbitrator-upsert'),
        {'wallet_address': target},
        format='json',
    )
    assert response.status_code == 201, response.data
    assert response.data['role'] == User.Role.ARBITRATOR
    user = User.objects.get(wallet_address=target)
    assert user.role == User.Role.ARBITRATOR


def test_admin_upsert_is_idempotent_and_upgrades_existing_user(admin_api):
    target = Account.create().address
    User.objects.create_user(wallet_address=target, role=User.Role.USER)

    first = admin_api.post(
        reverse('admin-arbitrator-upsert'),
        {'wallet_address': target},
        format='json',
    )
    second = admin_api.post(
        reverse('admin-arbitrator-upsert'),
        {'wallet_address': target.lower()},
        format='json',
    )
    assert first.status_code == 200
    assert second.status_code == 200
    assert User.objects.get(wallet_address=target).role == User.Role.ARBITRATOR


def test_admin_does_not_demote_existing_admin_on_grant(admin_api):
    target = Account.create().address
    User.objects.create_user(wallet_address=target, role=User.Role.ADMIN)

    response = admin_api.post(
        reverse('admin-arbitrator-upsert'),
        {'wallet_address': target},
        format='json',
    )
    assert response.status_code == 200
    assert response.data['role'] == User.Role.ADMIN


def test_admin_can_revoke_arbitrator_role(admin_api):
    target = Account.create().address
    User.objects.create_user(wallet_address=target, role=User.Role.ARBITRATOR)

    response = admin_api.delete(reverse('admin-arbitrator-destroy', kwargs={'wallet_address': target}))
    assert response.status_code == 204
    assert User.objects.get(wallet_address=target).role == User.Role.USER


def test_revoke_is_noop_for_missing_or_admin_users(admin_api):
    missing = Account.create().address
    assert admin_api.delete(reverse('admin-arbitrator-destroy', kwargs={'wallet_address': missing})).status_code == 204

    admin_target = Account.create().address
    User.objects.create_user(wallet_address=admin_target, role=User.Role.ADMIN)
    assert admin_api.delete(reverse('admin-arbitrator-destroy', kwargs={'wallet_address': admin_target})).status_code == 204
    assert User.objects.get(wallet_address=admin_target).role == User.Role.ADMIN


def test_non_admin_cannot_manage_arbitrator_roles(plain_api):
    target = Account.create().address
    create = plain_api.post(
        reverse('admin-arbitrator-upsert'),
        {'wallet_address': target},
        format='json',
    )
    destroy = plain_api.delete(reverse('admin-arbitrator-destroy', kwargs={'wallet_address': target}))
    assert create.status_code == 403
    assert destroy.status_code == 403
