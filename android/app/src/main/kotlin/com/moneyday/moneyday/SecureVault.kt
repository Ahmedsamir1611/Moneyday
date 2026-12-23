package com.moneyday.moneyday

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/// The ledger on the phone, sealed with a key the phone keeps and the app never
/// sees.
///
/// His rows sit in SharedPreferences, which is a plain file on the device. This
/// is the lock: an AES-256-GCM key in the Android Keystore, one per account, so
/// a value written for one account cannot be opened by another. The key never
/// leaves the Keystore, is not exportable, and needs no package: this is the
/// platform's own crypto, not a library.
///
/// Three rules this file is built around, because they are the difference
/// between encrypting his data and losing it:
///
///  * open() never creates a key. If the key for this account is not there, the
///    answer is "locked", not "a new key and a value that no longer matches
///    what is on disk". A new key over old rows is a lost ledger.
///  * a value that cannot be opened is reported as locked. It is never treated
///    as empty and never overwritten.
///  * selfTest() seals and opens a known string before the app trusts the lock,
///    so a broken or reset Keystore is found at startup rather than halfway
///    through a migration.
object SecureVault {
    private const val ALIAS_PREFIX = "moneyday.ledger.v1."
    private const val TRANSFORM = "AES/GCM/NoPadding"
    private const val TAG_BITS = 128
    private const val IV_BYTES = 12

    /// What a sealed value starts with, so a plaintext value written by an older
    /// build is recognisable and still readable.
    const val PREFIX = "v1:"

    private fun aliasFor(account: String): String {
        val who = account.trim().lowercase().ifEmpty { "local" }
        return ALIAS_PREFIX + who
    }

    private fun store(): KeyStore = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }

    /// The key for this account, made only when asked to make one.
    private fun key(account: String, create: Boolean): SecretKey? {
        val alias = aliasFor(account)
        val ks = store()
        if (ks.containsAlias(alias)) {
            val existing = ks.getEntry(alias, null) as? KeyStore.SecretKeyEntry
            return existing?.secretKey
        }
        if (!create) return null
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        generator.init(
            KeyGenParameterSpec.Builder(
                alias,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                // No user-authentication requirement: the app already has its
                // own lock, and tying this key to the lock screen would make the
                // ledger unreadable on a phone whose lock changed - which is the
                // one failure that would look like lost data.
                .setUserAuthenticationRequired(false)
                .build(),
        )
        return generator.generateKey()
    }

    /// Seal a plaintext value. Returns null when no key could be made.
    fun seal(account: String, plain: String): String? {
        return try {
            val secret = key(account, create = true) ?: return null
            val cipher = Cipher.getInstance(TRANSFORM)
            cipher.init(Cipher.ENCRYPT_MODE, secret)
            val iv = cipher.iv
            val body = cipher.doFinal(plain.toByteArray(Charsets.UTF_8))
            val packed = ByteArray(iv.size + body.size)
            System.arraycopy(iv, 0, packed, 0, iv.size)
            System.arraycopy(body, 0, packed, iv.size, body.size)
            PREFIX + Base64.encodeToString(packed, Base64.NO_WRAP)
        } catch (_: Exception) {
            null
        }
    }

    /// Open a sealed value. Null means it cannot be opened with this account's
    /// key - which the caller must treat as locked, never as empty.
    fun open(account: String, value: String): String? {
        if (!value.startsWith(PREFIX)) return null
        return try {
            val secret = key(account, create = false) ?: return null
            val packed = Base64.decode(value.substring(PREFIX.length), Base64.NO_WRAP)
            if (packed.size <= IV_BYTES) return null
            val iv = packed.copyOfRange(0, IV_BYTES)
            val body = packed.copyOfRange(IV_BYTES, packed.size)
            val cipher = Cipher.getInstance(TRANSFORM)
            cipher.init(Cipher.DECRYPT_MODE, secret, GCMParameterSpec(TAG_BITS, iv))
            String(cipher.doFinal(body), Charsets.UTF_8)
        } catch (_: Exception) {
            null
        }
    }

    /// Whether the lock works on this phone right now: a known string in, the
    /// same string out.
    fun selfTest(account: String): Boolean {
        val probe = "moneyday-self-test"
        val sealed = seal(account, probe) ?: return false
        return open(account, sealed) == probe
    }

    /// Whether a key already exists for this account. False with sealed values
    /// on disk is the locked state, and the caller says so instead of opening
    /// empty.
    fun hasKey(account: String): Boolean = try {
        store().containsAlias(aliasFor(account))
    } catch (_: Exception) {
        false
    }
}
