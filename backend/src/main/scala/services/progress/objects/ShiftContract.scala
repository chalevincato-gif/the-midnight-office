package services.progress.objects

import io.circe.{Decoder, Encoder}

enum ShiftContract(val wireName: String, val duration: Int, val strikeLimit: Int, val base: Int, val penalty: Int):
  case Standard extends ShiftContract("standard", 270, 3, 100, 30)
  case Office extends ShiftContract("office", 270, 3, 100, 30)
  case Circuit extends ShiftContract("circuit", 270, 3, 100, 30)
  case Precision extends ShiftContract("precision", 270, 2, 120, 45)
  case Extended extends ShiftContract("extended", 420, 3, 100, 30)
  case Daily extends ShiftContract("daily", 270, 3, 100, 30)

object ShiftContract:
  given Encoder[ShiftContract] = Encoder.encodeString.contramap(_.wireName)
  given Decoder[ShiftContract] = Decoder.decodeString.emap { name =>
    ShiftContract.values.find(_.wireName == name).toRight("Unknown shift contract")
  }
