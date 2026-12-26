package services.identity.objects.apiTypes

import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec

final case class Credentials(username: String, password: String)

object Credentials:
  given Codec[Credentials] = deriveCodec[Credentials]
