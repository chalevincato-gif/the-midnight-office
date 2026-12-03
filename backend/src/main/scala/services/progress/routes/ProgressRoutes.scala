package services.progress.routes

import services.progress.api.*
import services.progress.objects.apiTypes.*
import services.system.api.RegisteredOperation
import services.system.api.RegisteredOperation.*

object ProgressRoutes:
  val operations: List[RegisteredOperation] = List(
    securedWithoutInput[PlayerStatistics, GetPlayerStatsMessage](session => GetPlayerStatsMessage(session.userId)),
    secured[LetterRequest, PlayerStatistics, CollectLetterMessage]((session, input) =>
      CollectLetterMessage(session.userId, input.letterId)),
    secured[CollectItemRequest, PlayerStatistics, CollectItemMessage]((session, input) =>
      CollectItemMessage(session.userId, input.itemId)),
    secured[PlayTimeRequest, PlayerStatistics, RecordPlayTimeMessage]((session, input) =>
      RecordPlayTimeMessage(session.userId, input.eventId, input.seconds)),
    secured[ShiftRequest, PlayerStatistics, RecordShiftMessage]((session, input) =>
      RecordShiftMessage(session.userId, input))
  )
