package services.identity.utils

import cats.effect.IO
import java.security.{MessageDigest, SecureRandom}
import java.util.Base64
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec

private[identity] object Passwords:
  private val iterations = 600_000
  private val random = new SecureRandom()
  private val encoder = Base64.getEncoder
  private val decoder = Base64.getDecoder

  private[identity] def hash(password: String): IO[String] = IO.blocking {
    val salt = new Array[Byte](16)
    random.nextBytes(salt)
    s"${encoder.encodeToString(salt)}:${encoder.encodeToString(derive(password, salt))}"
  }

  private[identity] def verify(password: String, stored: Option[String]): IO[Boolean] = IO.blocking {
    val (salt, expected) = stored match
      case Some(value) =>
        val fields = value.split(":", 2)
        (decoder.decode(fields(0)), decoder.decode(fields(1)))
      case None => (new Array[Byte](16), new Array[Byte](32))
    MessageDigest.isEqual(derive(password, salt), expected) && stored.isDefined
  }

  private def derive(password: String, salt: Array[Byte]): Array[Byte] =
    val spec = new PBEKeySpec(password.toCharArray, salt, iterations, 256)
    try SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).getEncoded
    finally spec.clearPassword()
