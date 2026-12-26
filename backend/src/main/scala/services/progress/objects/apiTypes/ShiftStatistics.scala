package services.progress.objects.apiTypes

import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec
import java.time.Instant

final case class ShiftStatistics(
  shifts: Long,
  detected: Long,
  mistakes: Long,
  best_score: Int,
  best_streak: Int,
  play_seconds: Long,
  last_played: Option[Instant]
)

object ShiftStatistics:
  given Codec[ShiftStatistics] = deriveCodec[ShiftStatistics]
