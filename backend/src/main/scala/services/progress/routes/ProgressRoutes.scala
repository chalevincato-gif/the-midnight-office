package services.progress.routes

import services.identity.objects.AuthenticatedSession
import services.progress.api.*
import services.progress.objects.apiTypes.*
import services.system.api.RegisteredOperation
import services.system.api.RegisteredOperation.*

object ProgressRoutes:
  val operations: List[RegisteredOperation[AuthenticatedSession]] = List(
    securedWithoutInput[AuthenticatedSession, PlayerStatistics, GetPlayerStatsMessage](session => GetPlayerStatsMessage(session.userId)),
    secured[AuthenticatedSession, LetterRequest, PlayerStatistics, CollectLetterMessage]((session, input) =>
      CollectLetterMessage(session.userId, input.letterId)),
    secured[AuthenticatedSession, CollectItemRequest, PlayerStatistics, CollectItemMessage]((session, input) =>
      CollectItemMessage(session.userId, input.itemId)),
    secured[AuthenticatedSession, PlayTimeRequest, PlayerStatistics, RecordPlayTimeMessage]((session, input) =>
      RecordPlayTimeMessage(session.userId, input.eventId, input.seconds)),
    secured[AuthenticatedSession, ShiftRequest, PlayerStatistics, RecordShiftMessage]((session, input) =>
      RecordShiftMessage(session.userId, input.eventId, input.detected, input.mistakes,
        input.score, input.streak, input.seconds, input.playedAt, input.contract))
  )
