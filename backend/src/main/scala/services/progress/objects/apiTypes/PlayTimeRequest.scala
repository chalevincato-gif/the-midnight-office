package services.progress.objects.apiTypes

import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec

final case class PlayTimeRequest(eventId: java.util.UUID, seconds: Int)

object PlayTimeRequest:
  given Codec[PlayTimeRequest] = deriveCodec[PlayTimeRequest]
