import 'dart:convert';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Map<String, dynamic> _decodeGuidesJson(String raw) =>
    jsonDecode(raw) as Map<String, dynamic>;

class FlowNodeModel {
  final String label;
  final String detail;
  final String tag;

  const FlowNodeModel({
    required this.label,
    required this.detail,
    required this.tag,
  });

  factory FlowNodeModel.fromJson(Map<String, dynamic> j) => FlowNodeModel(
        label: j['label'] as String? ?? '',
        detail: j['detail'] as String? ?? '',
        tag: j['tag'] as String? ?? '',
      );
}

class TermCompareModel {
  final String otherTerm;
  final String thisPoint;
  final String otherPoint;
  final String takeaway;

  const TermCompareModel({
    required this.otherTerm,
    required this.thisPoint,
    required this.otherPoint,
    required this.takeaway,
  });

  factory TermCompareModel.fromJson(Map<String, dynamic> j) => TermCompareModel(
        otherTerm: j['other_term'] as String? ?? '',
        thisPoint: j['this_point'] as String? ?? '',
        otherPoint: j['other_point'] as String? ?? '',
        takeaway: j['takeaway'] as String? ?? '',
      );
}

class TermRichGuide {
  final String plainOneLiner;
  final String analogyTitle;
  final String analogy;
  final String exampleTitle;
  final List<String> exampleSteps;
  final List<FlowNodeModel> flowNodes;
  final TermCompareModel compare;
  final String formulaDecode;
  final String? demoType;

  const TermRichGuide({
    required this.plainOneLiner,
    required this.analogyTitle,
    required this.analogy,
    required this.exampleTitle,
    required this.exampleSteps,
    required this.flowNodes,
    required this.compare,
    required this.formulaDecode,
    this.demoType,
  });

  bool get hasInteractiveDemo => demoType != null && demoType!.isNotEmpty;

  factory TermRichGuide.fromJson(Map<String, dynamic> j) => TermRichGuide(
        plainOneLiner: j['plain_one_liner'] as String? ?? '',
        analogyTitle: j['analogy_title'] as String? ?? '',
        analogy: j['analogy'] as String? ?? '',
        exampleTitle: j['example_title'] as String? ?? '',
        exampleSteps: ((j['example_steps'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        flowNodes: ((j['flow_nodes'] as List?) ?? const [])
            .map((e) => FlowNodeModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        compare: TermCompareModel.fromJson(
          (j['compare'] as Map<String, dynamic>?) ?? const {},
        ),
        formulaDecode: j['formula_decode'] as String? ?? '',
        demoType: j['demo_type'] as String?,
      );
}

final glossaryGuidesProvider =
    FutureProvider<Map<String, TermRichGuide>>((ref) async {
  final raw = await rootBundle.loadString('assets/glossary_guides.json');
  final decoded = await compute(_decodeGuidesJson, raw);
  return decoded.map(
    (k, v) => MapEntry(k, TermRichGuide.fromJson(v as Map<String, dynamic>)),
  );
});
