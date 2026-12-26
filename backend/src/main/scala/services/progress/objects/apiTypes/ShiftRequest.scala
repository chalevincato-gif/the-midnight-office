package services.progress.objects.apiTypes

import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec
import services.progress.objects.ShiftContract
import java.util.UUID

final case class ShiftRequest(
  eventId: UUID, detected: Int, mistakes: Int, score: Int, streak: Int,
  seconds: Int, playedAt: Long, contract: Option[ShiftContract]
)

object ShiftRequest:
  given Codec[ShiftRequest] = deriveCodec[ShiftRequest]
