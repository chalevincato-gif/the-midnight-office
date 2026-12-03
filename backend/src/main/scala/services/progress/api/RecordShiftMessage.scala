package services.progress.api

import cats.effect.IO
import services.progress.objects.ShiftResult
import services.progress.objects.apiTypes.{PlayerStatistics, ShiftRequest}
import services.progress.tables.shifts.ShiftEventsTable
import services.system.api.APIMessage
import services.system.objects.ApiFailure
import java.sql.Connection
import java.time.Instant

final case class RecordShiftMessage(userId: Long, request: ShiftRequest) extends APIMessage[PlayerStatistics]:
  override def plan(connection: Connection): IO[PlayerStatistics] =
    for
      now <- IO.realTimeInstant
      _ <- IO.raiseUnless(valid(now))(ApiFailure.invalid("shift_invalid"))
      result = ShiftResult(request.eventId, request.detected, request.mistakes, request.score,
        request.streak, request.seconds, Instant.ofEpochSecond(request.playedAt))
      _ <- ShiftEventsTable.insert(connection, userId, result)
      stats <- GetPlayerStatsMessage(userId).plan(connection)
    yield stats

  private def valid(now: Instant): Boolean =
    val r = request
    val minScore = r.detected * 100 - r.mistakes * 30
    val maxScore = minScore + r.detected * 30 + r.detected * (r.detected - 1) / 2 * 15
    r.detected >= 0 && r.detected <= 5 && r.mistakes >= 0 && r.mistakes <= 3 &&
      r.streak >= (if r.detected == 0 then 0 else 1) && r.streak <= r.detected &&
      r.score >= minScore && r.score <= maxScore && r.seconds >= 0 && r.seconds <= 270 &&
      (r.detected == 5 || r.mistakes == 3 || r.seconds == 270) &&
      r.playedAt >= 0 && r.playedAt <= now.getEpochSecond + 300
