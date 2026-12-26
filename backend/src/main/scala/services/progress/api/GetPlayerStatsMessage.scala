package services.progress.api

import services.identity.objects.UserId

import cats.effect.IO
import services.identity.tables.users.UsersTable
import services.progress.objects.apiTypes.PlayerStatistics
import services.progress.tables.collectibles.UserCollectiblesTable
import services.progress.tables.letters.UserLettersTable
import services.progress.tables.playerStats.PlayerStatsTable
import services.progress.tables.shifts.ShiftEventsTable
import services.system.api.NoRequestMessage
import services.system.objects.ApiFailure
import java.sql.Connection

final case class GetPlayerStatsMessage(userId: UserId) extends NoRequestMessage[PlayerStatistics]:
  override def plan(connection: Connection): IO[PlayerStatistics] =
    for
      found <- UsersTable.findProfile(connection, userId)
      user <- IO.fromOption(found)(ApiFailure.unauthorized)
      letters <- UserLettersTable.list(connection, userId)
      items <- UserCollectiblesTable.list(connection, userId)
      seconds <- PlayerStatsTable.playSeconds(connection, userId)
      shifts <- ShiftEventsTable.statistics(connection, userId)
    yield PlayerStatistics(user.username, letters.size, letters, items, user.logins, seconds, shifts)
