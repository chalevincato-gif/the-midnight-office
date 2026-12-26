package services.progress.utils

import cats.effect.IO
import services.system.objects.ApiFailure

private[progress] object CollectionCatalog:
  private val letters = Set("key_inventory", "claim_photographs", "address_confirmation")
  private val items = Set("cleaning_round", "service_inventory", "booking_notice")

  private[progress] def requireLetter(id: String): IO[Unit] =
    IO.raiseUnless(letters.contains(id))(ApiFailure.invalid("letter_unknown"))

  private[progress] def requireItem(id: String): IO[Unit] =
    IO.raiseUnless(items.contains(id))(ApiFailure.invalid("item_unknown"))
