package services.identity.objects.apiTypes

import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec
import services.progress.objects.apiTypes.PlayerStatistics

final case class SignInResponse(token: String, stats: PlayerStatistics)

object SignInResponse:
  given Codec[SignInResponse] = deriveCodec[SignInResponse]
