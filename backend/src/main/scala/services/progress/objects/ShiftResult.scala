package services.progress.objects

import java.time.Instant
import java.util.UUID

final case class ShiftResult(id: UUID, detected: Int, mistakes: Int, score: Int, streak: Int, seconds: Int, playedAt: Instant)
