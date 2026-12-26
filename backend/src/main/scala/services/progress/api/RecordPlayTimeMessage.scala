package services.progress.api

import services.identity.objects.UserId

import cats.effect.IO
import services.progress.objects.apiTypes.PlayerStatistics
import services.progress.tables.playTimeEvents.PlayTimeEventsTable
import services.progress.tables.playerStats.PlayerStatsTable
import services.system.api.APIMessage
import services.system.objects.ApiFailure
import java.sql.Connection
import java.util.UUID

final case class RecordPlayTimeMessage(userId: UserId, eventId: UUID, seconds: Int)
    extends APIMessage[PlayerStatistics]:
  override def plan(connection: Connection): IO[PlayerStatistics] =
    for
      _ <- IO.raiseUnless(seconds >= 1 && seconds <= 15)(ApiFailure.invalid("seconds_invalid"))
      inserted <- PlayTimeEventsTable.insert(connection, userId, eventId, seconds)
      _ <- if inserted then PlayerStatsTable.addPlaySeconds(connection, userId, seconds) else IO.unit
      stats <- GetPlayerStatsMessage(userId).plan(connection)
    yield stats
