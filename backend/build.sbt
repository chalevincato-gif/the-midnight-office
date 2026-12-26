ThisBuild / scalaVersion := "3.3.3"
ThisBuild / organization := "casework"
ThisBuild / version := "1.1.0"

lazy val root = (project in file(".")).settings(
  name := "detective-casework-backend",
  scalacOptions ++= Seq("-deprecation", "-feature", "-unchecked"),
  libraryDependencies ++= Seq(
    "org.typelevel" %% "cats-effect" % "3.5.4",
    "org.http4s" %% "http4s-dsl" % "0.23.27",
    "org.http4s" %% "http4s-ember-server" % "0.23.27",
    "io.circe" %% "circe-generic" % "0.14.9",
    "io.circe" %% "circe-parser" % "0.14.9",
    "org.postgresql" % "postgresql" % "42.7.9",
    "org.slf4j" % "slf4j-simple" % "2.0.13"
  ),
  Compile / run / mainClass := Some("Main")
)
