from django.contrib.auth.base_user import BaseUserManager
from eth_utils import is_address, to_checksum_address


def normalize_wallet_address(wallet_address: str) -> str:
    """Return the EIP-55 checksummed form of a wallet address.

    Raises ``ValueError`` if the value is not a valid Ethereum address.
    """
    if not wallet_address or not is_address(wallet_address):
        raise ValueError('A valid Ethereum wallet address is required.')
    return to_checksum_address(wallet_address)


class UserManager(BaseUserManager):
    """Manager for wallet-authenticated users (no username/password)."""

    use_in_migrations = True

    def _create_user(self, wallet_address, password=None, **extra_fields):
        wallet_address = normalize_wallet_address(wallet_address)
        user = self.model(wallet_address=wallet_address, **extra_fields)
        if password:
            user.set_password(password)
        else:
            user.set_unusable_password()
        user.save(using=self._db)
        return user

    def create_user(self, wallet_address, password=None, **extra_fields):
        extra_fields.setdefault('is_staff', False)
        extra_fields.setdefault('is_superuser', False)
        return self._create_user(wallet_address, password, **extra_fields)

    def create_superuser(self, wallet_address, password=None, **extra_fields):
        extra_fields.setdefault('is_staff', True)
        extra_fields.setdefault('is_superuser', True)
        extra_fields.setdefault('role', 'admin')

        if extra_fields.get('is_staff') is not True:
            raise ValueError('Superuser must have is_staff=True.')
        if extra_fields.get('is_superuser') is not True:
            raise ValueError('Superuser must have is_superuser=True.')

        return self._create_user(wallet_address, password, **extra_fields)
