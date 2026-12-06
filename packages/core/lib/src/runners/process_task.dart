/// Names the one-off tasks (`flutter analyze`, `flutter test`) a runner can
/// start, so the Host and the apps agree on the id their output and status
/// arrive under.
abstract final class ProcessTask {
  static String id(String runnerId, String task) => '$runnerId:$task';
}
