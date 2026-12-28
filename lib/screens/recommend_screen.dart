import 'package:material_ui/material_ui.dart';

import '../data/design_store.dart';
import '../data/market_store.dart';
import '../models/bouquet.dart';
import '../models/recommend.dart';
import '../widgets/common.dart';
import 'composer_screen.dart';

const budgetSteps = [30000, 40000, 50000, 70000, 100000];

String budgetLabel(int won) =>
    won % 10000 == 0 ? '${won ~/ 10000}만 원' : formatWon(won);

/// 상황과 예산을 고르면 초안을 보여 준다.
class RecommendScreen extends StatefulWidget {
  const RecommendScreen({super.key, required this.store, required this.market});

  final DesignStore store;
  final MarketStore market;

  @override
  State<RecommendScreen> createState() => _RecommendScreenState();
}

class _RecommendScreenState extends State<RecommendScreen> {
  final _text = TextEditingController();
  Occasion? _occasion = Occasion.birthday;
  int _budget = 50000;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _open(Suggestion s) => openPage<void>(
    context,
    ComposerScreen(
      store: widget.store,
      market: widget.market,
      initial: s.bouquet.toJson(),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final results = recommend(
      occasion: _occasion,
      budget: _budget,
      text: _text.text,
      month: widget.market.clock().month,
    );
    final written = parseBudget(_text.text);
    return Scaffold(
      appBar: AppBar(title: const Text('추천받기')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          const Text('어떤 날인가요?', style: strongStyle),
          const SizedBox(height: 8),
          Choices<Occasion>(
            values: Occasion.values,
            selected: _occasion,
            label: (o) => o.label,
            onSelected: (o) => setState(() => _occasion = o),
          ),
          const SizedBox(height: 16),
          const Text('예산은 얼마인가요?', style: strongStyle),
          const SizedBox(height: 8),
          Choices<int>(
            values: budgetSteps,
            // 문장에 금액을 적으면 그 금액을 따른다.
            selected: written == null ? _budget : null,
            label: budgetLabel,
            onSelected: (b) => setState(() => _budget = b),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _text,
            maxLength: 60,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: '원하는 느낌 (선택)',
              hintText: '예: 차분한 느낌으로 4만 원, 백합은 빼고',
            ),
          ),
          Text(
            results.isEmpty ? '이 조건으로는 만들기 어려워요' : '초안 ${results.length}개',
            style: headingStyle,
          ),
          const SizedBox(height: 4),
          Text(
            results.isEmpty
                ? '예산을 조금 올리거나 빼고 싶은 꽃을 줄여 보세요.'
                : '예산 ${budgetLabel(written ?? _budget)} 안에서 지금 구하기 쉬운 꽃으로 골랐어요. 가격은 예시예요.',
            style: noteStyle,
          ),
          const SizedBox(height: 12),
          for (final s in results)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Panel(
                onTap: () => _open(s),
                child: Row(
                  children: [
                    SizedBox(
                      width: 116,
                      height: 142,
                      child: BouquetTile(
                        bouquet: s.bouquet.toJson(),
                        radius: 6,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.name, style: strongStyle),
                          Text(
                            '${s.bouquet.stems.length}송이, 예시 ${formatWon(s.bouquet.totalPrice)}',
                            style: noteStyle,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            s.bouquet.flowerLines.map((l) => l.name).join(', '),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: noteStyle,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
