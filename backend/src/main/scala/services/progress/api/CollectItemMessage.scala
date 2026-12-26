package services.progress.api

import services.identity.objects.UserId

import cats.effect.IO
import services.progress.objects.apiTypes.PlayerStatistics
import services.progress.tables.collectibles.UserCollectiblesTable
import services.progress.utils.CollectionCatalog
import services.system.api.APIMessage
import java.sql.Connection

final case class CollectItemMessage(userId: UserId, itemId: String) extends APIMessage[PlayerStatistics]:
  override def plan(connection: Connection): IO[PlayerStatistics] =
    for
      _ <- CollectionCatalog.requireItem(itemId)
      _ <- UserCollectiblesTable.insert(connection, userId, itemId)
      stats <- GetPlayerStatsMessage(userId).plan(connection)
    yield stats
