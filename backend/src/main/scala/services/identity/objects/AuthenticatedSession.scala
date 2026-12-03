package services.identity.objects

final case class AuthenticatedSession(userId: Long, tokenHash: String)
