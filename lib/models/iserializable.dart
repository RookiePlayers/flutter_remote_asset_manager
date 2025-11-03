abstract class ISerializable {
  Map<String, dynamic> toJson();
  ISerializable fromJson(Map<String, dynamic> json);
}
