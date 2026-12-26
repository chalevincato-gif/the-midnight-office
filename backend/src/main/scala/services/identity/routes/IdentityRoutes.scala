package services.identity.routes

import services.identity.api.{LoginUserMessage, LogoutUserMessage, RegisterUserMessage}
import services.identity.objects.AuthenticatedSession
import services.identity.objects.apiTypes.{Credentials, LogoutResponse, SignInResponse}
import services.system.api.RegisteredOperation
import services.system.api.RegisteredOperation.*

object IdentityRoutes:
  val operations: List[RegisteredOperation[AuthenticatedSession]] = List(
    public[Credentials, SignInResponse, RegisterUserMessage](RegisterUserMessage.apply),
    public[Credentials, SignInResponse, LoginUserMessage](LoginUserMessage.apply),
    securedWithoutInput[AuthenticatedSession, LogoutResponse, LogoutUserMessage](LogoutUserMessage.apply)
  )
