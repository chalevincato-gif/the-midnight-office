package services.progress.api

import cats.effect.IO
import services.progress.objects.apiTypes.PlayerStatistics
import services.progress.tables.letters.UserLettersTable
import services.progress.utils.CollectionCatalog
import services.system.api.APIMessage
import java.sql.Connection

final case class CollectLetterMessage(userId: Long, letterId: String) extends APIMessage[PlayerStatistics]:
  override def plan(connection: Connection): IO[PlayerStatistics] =
    for
      _ <- CollectionCatalog.requireLetter(letterId)
      _ <- UserLettersTable.insert(connection, userId, letterId)
      stats <- GetPlayerStatsMessage(userId).plan(connection)
    yield stats
