import '../balance.dart';

class ClusterState {
  ClusterState({this.cores = Balance.startCores, this.clockLv = 0, this.hbmLv = 0});

  int cores;
  int clockLv;
  int hbmLv;

  ClusterState copy() => ClusterState(cores: cores, clockLv: clockLv, hbmLv: hbmLv);

  Map<String, dynamic> toJson() => {'cores': cores, 'clockLv': clockLv, 'hbmLv': hbmLv};

  static ClusterState fromJson(Map<String, dynamic> j) => ClusterState(
        cores: (j['cores'] as num? ?? Balance.startCores).toInt(),
        clockLv: (j['clockLv'] as num? ?? 0).toInt(),
        hbmLv: (j['hbmLv'] as num? ?? 0).toInt(),
      );
}
