package services.progress.objects.apiTypes

import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec

final case class PlayerStatistics(username: String, letters: Int, letter_ids: List[String], collected: List[String], logins: Int, play_seconds: Long, midnight: ShiftStatistics)

object PlayerStatistics:
  given Codec[PlayerStatistics] = deriveCodec[PlayerStatistics]
