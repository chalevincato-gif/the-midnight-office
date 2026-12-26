package services.identity.objects.apiTypes

import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec

final case class LogoutResponse(revoked: Boolean)

object LogoutResponse:
  given Codec[LogoutResponse] = deriveCodec[LogoutResponse]
