package services.progress.api

import services.identity.objects.UserId

import cats.effect.IO
import services.progress.objects.{ShiftContract, ShiftResult}
import services.progress.objects.apiTypes.PlayerStatistics
import services.progress.tables.shifts.ShiftEventsTable
import services.system.api.APIMessage
import services.system.objects.ApiFailure
import java.sql.Connection
import java.time.Instant
import java.util.UUID

final case class RecordShiftMessage(
  userId: UserId, eventId: UUID, detected: Int, mistakes: Int, score: Int,
  streak: Int, seconds: Int, playedAt: Long, contract: Option[ShiftContract]
) extends APIMessage[PlayerStatistics]:
  override def plan(connection: Connection): IO[PlayerStatistics] =
    for
      now <- IO.realTimeInstant
      rules = contract.fold(ShiftContract.values.toList)(List(_))
      _ <- IO.raiseUnless(rules.exists(valid(_, now)))(ApiFailure.invalid("shift_invalid"))
      result = ShiftResult(eventId, detected, mistakes, score, streak, seconds, Instant.ofEpochSecond(playedAt))
      _ <- ShiftEventsTable.insert(connection, userId, result)
      stats <- GetPlayerStatsMessage(userId).plan(connection)
    yield stats

  private def valid(rules: ShiftContract, now: Instant): Boolean =
    if detected < 0 || detected > 5 || mistakes < 0 || mistakes > rules.strikeLimit ||
      streak < (if detected == 0 then 0 else 1) || streak > detected
    then false
    else
      val baseScore = detected * rules.base - mistakes * rules.penalty
      val minScore = baseScore + streak * (streak - 1) / 2 * 15
      val maxScore = baseScore + detected * 30 + detected * (detected - 1) / 2 * 15
      score >= minScore && score <= maxScore && seconds >= 0 && seconds <= rules.duration &&
        (detected == 5 || mistakes == rules.strikeLimit || seconds == rules.duration) &&
        playedAt >= 0 && playedAt <= now.getEpochSecond + 300
