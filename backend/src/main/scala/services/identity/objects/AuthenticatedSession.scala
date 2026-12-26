package services.identity.objects

final case class AuthenticatedSession(userId: UserId, tokenHash: String)
