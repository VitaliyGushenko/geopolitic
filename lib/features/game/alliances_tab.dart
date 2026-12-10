import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/country_flag.dart';
import '../common/ui_kit.dart';
import '../diplomacy/official_letter_dialog.dart';

import 'package:geopolitica/features/common/app_colors.dart';

const Color _tradeColor = Color(0xFF7FD1B9);
const Color _militaryColor = Color(0xFFC0392B);

Color _allianceColor(sim.AllianceType type) =>
    type == sim.AllianceType.military ? _militaryColor : _tradeColor;

/// Вкладка мировых союзов.
class WorldAlliancesTab extends StatelessWidget {
  const WorldAlliancesTab({
    super.key,
    required this.controller,
    this.onShowOnMap,
  });

  final GameController controller;
  final ValueChanged<sim.Alliance>? onShowOnMap;

  @override
  Widget build(BuildContext context) {
    final myAlliances = controller.myAlliances;
    final worldAlliances = controller.worldAlliances
        .where(
          (alliance) => !alliance.involves(controller.state.playerCountryId),
        )
        .toList(growable: false);
    final pending = <(sim.Alliance, sim.AllianceRequest)>[];
    for (final alliance in controller.state.alliances) {
      for (final request in alliance.requests) {
        final playerId = controller.state.playerCountryId;
        final playerIsTarget =
            request.kind == sim.AllianceRequestKind.invite &&
            request.countryId == playerId;
        final playerMustVote =
            alliance.involves(playerId) &&
            (request.kind == sim.AllianceRequestKind.application ||
                request.kind == sim.AllianceRequestKind.warJoin) &&
            !request.hasVote(playerId);
        final playerInitiatedWar =
            request.kind == sim.AllianceRequestKind.warJoin &&
            request.initiatorId == playerId;
        if (playerIsTarget || playerMustVote || playerInitiatedWar) {
          pending.add((alliance, request));
        }
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Союзы мира',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.65),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            FilledButton.icon(
              onPressed: () => _createAlliance(context),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Создать союз'),
            ),
          ],
        ),
        if (pending.isNotEmpty) ...[
          const SizedBox(height: 12),
          const _SectionTitle('Заявки и приглашения'),
          const SizedBox(height: 8),
          for (final entry in pending) ...[
            _PendingRequestCard(
              controller: controller,
              alliance: entry.$1,
              request: entry.$2,
            ),
            const SizedBox(height: 8),
          ],
        ],
        const SizedBox(height: 12),
        if (myAlliances.isNotEmpty) ...[
          const _SectionTitle('Мои союзы'),
          const SizedBox(height: 8),
          for (final alliance in myAlliances) ...[
            _AllianceCard(
              controller: controller,
              alliance: alliance,
              onTap: () => _openDetails(context, alliance),
            ),
            const SizedBox(height: 10),
          ],
        ] else ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.text.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              'Вы пока не состоите в союзах. Создайте свой союз или '
              'подайте заявку в мировой блок из списка ниже.',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.5),
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        const _SectionTitle('Мировые союзы'),
        const SizedBox(height: 8),
        if (worldAlliances.isEmpty)
          Text(
            'Других союзов пока нет.',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.45),
              fontSize: 11,
            ),
          )
        else
          for (final alliance in worldAlliances) ...[
            _AllianceCard(
              controller: controller,
              alliance: alliance,
              onTap: () => _openDetails(context, alliance),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  Future<void> _createAlliance(BuildContext context) async {
    final data = await showDialog<_CreateAllianceData>(
      context: context,
      builder: (context) => _CreateAllianceDialog(controller: controller),
    );
    if (data == null || !context.mounted) return;
    final outcome = controller.createAlliance(
      data.targetId,
      data.type,
      data.name,
    );
    _showMessage(context, outcome.message, outcome.ok && outcome.accepted);
    final decision = outcome.decision;
    if (decision == null || !context.mounted) return;
    final accepted = decision.accepted;
    await showOfficialLetterDialog(
      context,
      state: controller.state,
      fromCountryId: data.targetId,
      title: accepted ? 'Союз создан' : 'Предложение союза отклонено',
      body: accepted
          ? 'Мы рассмотрели предложение о создании союза '
                '«${data.name}» и принимаем его. ${outcome.message}'
          : 'Мы рассмотрели предложение о создании союза '
                '«${data.name}» и вынуждены отказать. ${outcome.message}',
      decision: decision,
    );
  }

  Future<void> _openDetails(BuildContext context, sim.Alliance alliance) async {
    final showMap = await showDialog<bool>(
      context: context,
      builder: (context) => _AllianceDetailsDialog(
        controller: controller,
        allianceId: alliance.id,
        canShowOnMap: onShowOnMap != null,
      ),
    );
    if (showMap == true && onShowOnMap != null) {
      final latest = controller.allianceById(alliance.id);
      if (latest != null) onShowOnMap!(latest);
    }
  }

  void _showMessage(BuildContext context, String message, bool good) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: good ? const Color(0xFF1F6B4F) : null,
        ),
      );
  }
}

class _AllianceCard extends StatelessWidget {
  const _AllianceCard({
    required this.controller,
    required this.alliance,
    required this.onTap,
  });

  final GameController controller;
  final sim.Alliance alliance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = _allianceColor(alliance.type);
    final founder = controller.state.countries[alliance.founderId];
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CountryFlag(
                    countryId: alliance.founderId,
                    width: 30,
                    height: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          alliance.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${alliance.type.label} · '
                          '${alliance.members.length} участников',
                          style: TextStyle(
                            color: color.withValues(alpha: 0.9),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    color: AppColors.text.withValues(alpha: 0.38),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Основатель: ${founder?.name ?? alliance.founderId} · '
                'с ${_formatDate(_dateForDay(alliance.createdDay))}',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.45),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PendingRequestCard extends StatelessWidget {
  const _PendingRequestCard({
    required this.controller,
    required this.alliance,
    required this.request,
  });

  final GameController controller;
  final sim.Alliance alliance;
  final sim.AllianceRequest request;

  @override
  Widget build(BuildContext context) {
    final playerId = controller.state.playerCountryId;
    final kind = request.kind;
    final isInvite = kind == sim.AllianceRequestKind.invite;
    final isWarJoin = kind == sim.AllianceRequestKind.warJoin;
    final isTarget = isInvite && request.countryId == playerId;
    final applicant = controller.state.countries[request.countryId];
    final war = isWarJoin ? sim.warById(controller.state, request.warId) : null;
    final allyLeader = war == null || request.warSide == null
        ? null
        : (request.warSide == sim.WarSide.attacker
              ? war.attackerId
              : war.defenderId);
    final enemyLeader = war == null || request.warSide == null
        ? null
        : (request.warSide == sim.WarSide.attacker
              ? war.defenderId
              : war.attackerId);
    final votes = request.votes;
    final yes = votes.values.where((v) => v).length;
    final no = votes.values.where((v) => !v).length;
    final canVoteWar =
        isWarJoin && !request.hasVote(playerId) && alliance.involves(playerId);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x55FFD166)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isInvite
                ? '${alliance.name} приглашает вас'
                : isWarJoin
                ? 'Голосование: вступление в войну'
                : 'Заявка в «${alliance.name}»',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            isInvite
                ? 'Вступить в ${alliance.type.label.toLowerCase()}?'
                : isWarJoin
                ? (war == null
                      ? 'Война уже завершилась.'
                      : '${alliance.name}: за '
                            '${controller.state.countries[allyLeader]?.name ?? allyLeader} '
                            'против ${controller.state.countries[enemyLeader]?.name ?? enemyLeader}. '
                            'Голоса: $yes за, $no против.')
                : '${applicant?.name ?? request.countryId} просит приёма. '
                      'Голоса: $yes за, $no против.',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.55),
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (isInvite && isTarget) ...[
                FilledButton(
                  onPressed: () => _run(
                    context,
                    controller.acceptAllianceInvite(alliance.id, request.id),
                  ),
                  child: const Text('Принять'),
                ),
                OutlinedButton(
                  onPressed: () => _run(
                    context,
                    controller.declineAllianceInvite(alliance.id, request.id),
                  ),
                  child: const Text('Отклонить'),
                ),
              ] else if (isWarJoin && canVoteWar) ...[
                FilledButton(
                  onPressed: () => _run(
                    context,
                    controller.voteAllianceWarJoin(
                      alliance.id,
                      request.id,
                      true,
                    ),
                  ),
                  child: const Text('За войну'),
                ),
                OutlinedButton(
                  onPressed: () => _run(
                    context,
                    controller.voteAllianceWarJoin(
                      alliance.id,
                      request.id,
                      false,
                    ),
                  ),
                  child: const Text('Против'),
                ),
              ] else if (!isInvite &&
                  !isWarJoin &&
                  !request.hasVote(playerId)) ...[
                FilledButton(
                  onPressed: () => _run(
                    context,
                    controller.voteAllianceRequest(
                      alliance.id,
                      request.id,
                      true,
                    ),
                  ),
                  child: const Text('За'),
                ),
                OutlinedButton(
                  onPressed: () => _run(
                    context,
                    controller.voteAllianceRequest(
                      alliance.id,
                      request.id,
                      false,
                    ),
                  ),
                  child: const Text('Против'),
                ),
              ] else
                Text(
                  'Ожидаем остальные голоса.',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.45),
                    fontSize: 11,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _run(BuildContext context, sim.AllianceOutcome outcome) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(outcome.message)));
  }
}

class _AllianceDetailsDialog extends StatelessWidget {
  const _AllianceDetailsDialog({
    required this.controller,
    required this.allianceId,
    required this.canShowOnMap,
  });

  final GameController controller;
  final String allianceId;
  final bool canShowOnMap;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final alliance = controller.allianceById(allianceId);
        if (alliance == null) {
          return AlertDialog(
            title: const Text('Союз распущен'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Закрыть'),
              ),
            ],
          );
        }
        final state = controller.state;
        final isMember = alliance.involves(state.playerCountryId);
        final color = _allianceColor(alliance.type);
        final block = isMember
            ? null
            : controller.allianceJoinBlock(alliance.id, state.playerCountryId);
        final totalGdp = alliance.members.fold<double>(
          0,
          (sum, id) => sum + (state.countries[id]?.gdp ?? 0),
        );
        final totalArmy = alliance.members.fold<double>(
          0,
          (sum, id) => sum + (state.countries[id]?.army ?? 0),
        );

        return AlertDialog(
          title: Row(
            children: [
              Icon(
                alliance.type == sim.AllianceType.military
                    ? Icons.shield_outlined
                    : Icons.local_shipping_outlined,
                color: color,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(alliance.name),
                    Text(
                      [
                        alliance.type.label,
                        if (sim
                            .institutionLabel(alliance.institution)
                            .isNotEmpty)
                          sim.institutionLabel(alliance.institution),
                      ].join(' · '),
                      style: TextStyle(
                        color: color,
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _InfoRow(
                    label: 'Основатель',
                    value:
                        state.countries[alliance.founderId]?.name ??
                        alliance.founderId,
                  ),
                  _InfoRow(
                    label: 'Создан',
                    value: _formatDate(_dateForDay(alliance.createdDay)),
                  ),
                  _InfoRow(
                    label: 'Участники',
                    value: '${alliance.members.length}',
                  ),
                  _InfoRow(
                    label: 'ВВП союза',
                    value: '${totalGdp.toStringAsFixed(0)} млрд',
                  ),
                  _InfoRow(
                    label: 'Армия союза',
                    value: '${totalArmy.toStringAsFixed(0)} тыс.',
                  ),
                  if (sim.institutionRules(alliance.institution).isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        sim.institutionRules(alliance.institution),
                        style: TextStyle(
                          color: AppColors.text.withValues(alpha: 0.6),
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ),
                  if (sim
                      .institutionEffectLabel(alliance.institution)
                      .isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        sim.institutionEffectLabel(alliance.institution),
                        style: const TextStyle(
                          color: Color(0xFFB26A00),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  const _SectionTitle('Участники'),
                  const SizedBox(height: 6),
                  for (final memberId in alliance.members)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          CountryFlag(
                            countryId: memberId,
                            width: 26,
                            height: 17,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              state.countries[memberId]?.name ?? memberId,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          if (memberId == alliance.founderId)
                            Text(
                              'основатель',
                              style: TextStyle(
                                color: color.withValues(alpha: 0.8),
                                fontSize: 11,
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (alliance.requests.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const _SectionTitle('Активные заявки'),
                    const SizedBox(height: 6),
                    for (final request in alliance.requests)
                      _RequestRow(
                        controller: controller,
                        alliance: alliance,
                        request: request,
                      ),
                  ],
                  if (!isMember && block != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      block,
                      style: const TextStyle(
                        color: Color(0xFFC0392B),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Закрыть'),
            ),
            if (canShowOnMap)
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).pop(true),
                icon: const Icon(Icons.map_outlined, size: 18),
                label: const Text('На карте'),
              ),
            if (isMember)
              TextButton(
                onPressed: () => _leave(context, alliance),
                child: const Text('Выйти'),
              )
            else
              FilledButton(
                onPressed: block == null
                    ? () => _apply(context, alliance)
                    : null,
                child: const Text('Подать заявку'),
              ),
            if (isMember)
              FilledButton(
                onPressed: () => _invite(context, alliance),
                child: const Text('Пригласить'),
              ),
            if (isMember && controller.activeWars.isNotEmpty)
              TextButton(
                onPressed: () => _callAlly(context, alliance),
                child: const Text('Позвать в войну'),
              ),
          ],
        );
      },
    );
  }

  Future<void> _callAlly(BuildContext context, sim.Alliance alliance) async {
    final wars = controller.activeWars;
    if (wars.isEmpty) return;
    var war = wars.first;
    if (wars.length > 1) {
      final selectedWar = await showDialog<sim.War>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('В какую войну позвать союзника?'),
          children: [
            for (final item in wars)
              SimpleDialogOption(
                onPressed: () => Navigator.of(context).pop(item),
                child: Text('${item.attackerId} против ${item.defenderId}'),
              ),
          ],
        ),
      );
      if (selectedWar == null || !context.mounted) return;
      war = selectedWar;
    }
    final playerId = controller.state.playerCountryId;
    final candidates = alliance.members
        .where((id) => id != playerId && !war.involves(id))
        .toList(growable: false);
    if (candidates.isEmpty) {
      _show(context, 'Все союзники уже участвуют в этой войне.');
      return;
    }
    final allyId = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Позвать союзника'),
        children: [
          for (final id in candidates)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(id),
              child: Row(
                children: [
                  Expanded(
                    child: Text(controller.state.countries[id]?.name ?? id),
                  ),
                  Text(
                    '${controller.allyCallChance(war.id, id)}%',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    if (allyId == null || !context.mounted) return;
    final outcome = controller.callAllyToWar(war.id, allyId);
    _show(context, outcome.message);
  }

  Future<void> _invite(BuildContext context, sim.Alliance alliance) async {
    final target = await showDialog<String>(
      context: context,
      builder: (context) => _AllianceCountryPicker(
        controller: controller,
        alliance: alliance,
        title: 'Пригласить в союз',
        mode: _PickerMode.invite,
      ),
    );
    if (target == null || !context.mounted) return;
    final outcome = controller.inviteToAlliance(alliance.id, target);
    _show(context, outcome.message);
    final decision = outcome.decision;
    if (decision == null || !context.mounted) return;
    final accepted = decision.accepted;
    await showOfficialLetterDialog(
      context,
      state: controller.state,
      fromCountryId: target,
      title: accepted ? 'Приглашение принято' : 'Приглашение отклонено',
      body: accepted
          ? 'Мы рассмотрели приглашение в союз «${alliance.name}» и '
                'принимаем его. ${outcome.message}'
          : 'Мы рассмотрели приглашение в союз «${alliance.name}» и '
                'вынуждены отказать. ${outcome.message}',
      decision: decision,
    );
  }

  Future<void> _apply(BuildContext context, sim.Alliance alliance) async {
    final outcome = controller.applyToAlliance(alliance.id);
    _show(context, outcome.message);
  }

  Future<void> _leave(BuildContext context, sim.Alliance alliance) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Выйти из союза?'),
        content: Text('Вы покинете «${alliance.name}».'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Выйти'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final outcome = controller.leaveAlliance(alliance.id);
    _show(context, outcome.message);
  }

  void _show(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _RequestRow extends StatelessWidget {
  const _RequestRow({
    required this.controller,
    required this.alliance,
    required this.request,
  });

  final GameController controller;
  final sim.Alliance alliance;
  final sim.AllianceRequest request;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final country = state.countries[request.countryId];
    final isInvite = request.kind == sim.AllianceRequestKind.invite;
    final isWarJoin = request.kind == sim.AllianceRequestKind.warJoin;
    final isPlayer = request.countryId == state.playerCountryId;
    final war = isWarJoin ? sim.warById(state, request.warId) : null;
    final allyLeader = war == null || request.warSide == null
        ? null
        : (request.warSide == sim.WarSide.attacker
              ? war.attackerId
              : war.defenderId);
    final enemyLeader = war == null || request.warSide == null
        ? null
        : (request.warSide == sim.WarSide.attacker
              ? war.defenderId
              : war.attackerId);
    final playerCanVote =
        alliance.involves(state.playerCountryId) &&
        (request.kind == sim.AllianceRequestKind.application || isWarJoin) &&
        !request.hasVote(state.playerCountryId) &&
        !(isInvite && isPlayer);
    final yes = request.votes.values.where((v) => v).length;
    final no = request.votes.values.where((v) => !v).length;

    return Container(
      padding: const EdgeInsets.all(8),
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isWarJoin
                ? 'Война: '
                      '${state.countries[allyLeader]?.name ?? allyLeader} '
                      'против '
                      '${state.countries[enemyLeader]?.name ?? enemyLeader}'
                : '${country?.name ?? request.countryId} · '
                      '${isInvite ? 'приглашение' : 'заявка'}',
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
          Text(
            'Голоса: $yes за, $no против · до '
            '${_formatDate(_dateForDay(request.expiresDay))}',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.45),
              fontSize: 11,
            ),
          ),
          if (isInvite && isPlayer) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              children: [
                FilledButton(
                  onPressed: () => _run(
                    context,
                    controller.acceptAllianceInvite(alliance.id, request.id),
                  ),
                  child: const Text('Принять'),
                ),
                OutlinedButton(
                  onPressed: () => _run(
                    context,
                    controller.declineAllianceInvite(alliance.id, request.id),
                  ),
                  child: const Text('Отклонить'),
                ),
              ],
            ),
          ] else if (playerCanVote) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              children: [
                FilledButton(
                  onPressed: () => _run(
                    context,
                    isWarJoin
                        ? controller.voteAllianceWarJoin(
                            alliance.id,
                            request.id,
                            true,
                          )
                        : controller.voteAllianceRequest(
                            alliance.id,
                            request.id,
                            true,
                          ),
                  ),
                  child: Text(isWarJoin ? 'За войну' : 'За'),
                ),
                OutlinedButton(
                  onPressed: () => _run(
                    context,
                    isWarJoin
                        ? controller.voteAllianceWarJoin(
                            alliance.id,
                            request.id,
                            false,
                          )
                        : controller.voteAllianceRequest(
                            alliance.id,
                            request.id,
                            false,
                          ),
                  ),
                  child: const Text('Против'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _run(BuildContext context, sim.AllianceOutcome outcome) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(outcome.message)));
  }
}

class _CreateAllianceData {
  const _CreateAllianceData(this.type, this.targetId, this.name);

  final sim.AllianceType type;
  final String targetId;
  final String name;
}

class _CreateAllianceDialog extends StatefulWidget {
  const _CreateAllianceDialog({required this.controller});

  final GameController controller;

  @override
  State<_CreateAllianceDialog> createState() => _CreateAllianceDialogState();
}

class _CreateAllianceDialogState extends State<_CreateAllianceDialog> {
  sim.AllianceType _type = sim.AllianceType.military;
  String? _targetId;
  String _query = '';
  final TextEditingController _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String? _createBlock(sim.WorldState state, sim.CountryState country) {
    final relation = sim.relationBetween(
      state,
      state.playerCountryId,
      country.id,
    );
    if (relation < sim.allianceThreshold(_type)) {
      return 'нужны отношения ≥ ${sim.allianceThreshold(_type)}';
    }
    if (_type == sim.AllianceType.military &&
        sim.isInMilitaryAlliance(state, country.id)) {
      final alliance = sim.militaryAllianceOf(state, country.id);
      return alliance == null
          ? 'уже в военном союзе'
          : 'уже в военном союзе «${alliance.name}»';
    }
    if (sim.warBetween(state, state.playerCountryId, country.id) != null) {
      return 'идёт война';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.controller.state;
    final countries =
        state.countries.values
            .where((country) => country.id != state.playerCountryId)
            .where((country) {
              final query = _query.trim().toLowerCase();
              if (query.isEmpty) return true;
              return country.name.toLowerCase().contains(query) ||
                  country.id.toLowerCase().contains(query);
            })
            .toList(growable: false)
          ..sort((a, b) {
            final ra = sim.relationBetween(state, state.playerCountryId, a.id);
            final rb = sim.relationBetween(state, state.playerCountryId, b.id);
            return rb.compareTo(ra);
          });

    final dialogHeight = (MediaQuery.sizeOf(context).height * 0.72).clamp(
      340.0,
      560.0,
    );
    final dialogWidth = (MediaQuery.sizeOf(context).width - 48).clamp(
      300.0,
      560.0,
    );
    final selectedChance = _targetId == null
        ? null
        : widget.controller.allianceAcceptanceChance(_targetId!, [
            state.playerCountryId,
          ], _type);
    final selectedName = _targetId == null
        ? ''
        : state.countries[_targetId!]?.name ?? _targetId!;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      backgroundColor: AppColors.surfaceAlt,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: SizedBox(
        width: dialogWidth,
        height: dialogHeight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 8, 0),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Создать союз',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SegmentedButton<sim.AllianceType>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: sim.AllianceType.military,
                        label: Text('Военный'),
                        icon: Icon(Icons.shield_outlined, size: 16),
                      ),
                      ButtonSegment(
                        value: sim.AllianceType.trade,
                        label: Text('Торговый'),
                        icon: Icon(Icons.local_shipping_outlined, size: 16),
                      ),
                    ],
                    selected: {_type},
                    onSelectionChanged: (value) {
                      setState(() {
                        _type = value.first;
                        _targetId = null;
                      });
                    },
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _type == sim.AllianceType.trade
                        ? 'Торговый союз: торговый доход, '
                              '+0,2 п.п. роста ВВП за участника '
                              'и 8% снабжения ресурсами.'
                        : 'Военный союз: совместная оборона и вступление '
                              'в войны на стороне союзника.',
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.55),
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _name,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Название союза',
                      hintText: 'Например, Северный оборонительный союз',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    onChanged: (value) => setState(() => _query = value),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Найти страну',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: countries.isEmpty
                    ? Center(
                        child: Text(
                          'Ничего не найдено.',
                          style: TextStyle(
                            color: AppColors.text.withValues(alpha: 0.5),
                            fontSize: 12,
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: countries.length,
                        itemBuilder: (context, index) {
                          final country = countries[index];
                          final block = _createBlock(state, country);
                          final enabled = block == null;
                          final selected = enabled && country.id == _targetId;
                          final relation = sim.relationBetween(
                            state,
                            state.playerCountryId,
                            country.id,
                          );
                          return ListTile(
                            enabled: enabled,
                            selected: selected,
                            selectedTileColor: const Color(0x2239D98A),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            dense: true,
                            leading: CountryFlag(
                              countryId: country.id,
                              width: 28,
                              height: 18,
                            ),
                            title: Text(country.name),
                            subtitle: Text(
                              'Отношения +$relation'
                              '${block == null ? '' : ' · $block'}',
                              style: const TextStyle(fontSize: 11),
                            ),
                            trailing: selected
                                ? const Icon(
                                    Icons.check_circle,
                                    color: Color(0xFF1E8E5A),
                                  )
                                : !enabled
                                ? Icon(
                                    Icons.lock_outline,
                                    size: 16,
                                    color: AppColors.text.withValues(
                                      alpha: 0.38,
                                    ),
                                  )
                                : null,
                            onTap: enabled
                                ? () {
                                    setState(() {
                                      _targetId = country.id;
                                      if (_name.text.trim().isEmpty) {
                                        _name.text =
                                            'Союз ${state.player.name} и ${country.name}';
                                      }
                                    });
                                  }
                                : null,
                          );
                        },
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (selectedChance != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                      child: Text(
                        'Шанс, что $selectedName примет предложение: '
                        '$selectedChance%.',
                        style: TextStyle(
                          color: selectedChance >= 50
                              ? const Color(0xFF1E8E5A)
                              : const Color(0xFFB26A00),
                          fontSize: 11,
                        ),
                      ),
                    ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Отмена'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed:
                            _targetId == null || _name.text.trim().isEmpty
                            ? null
                            : () => Navigator.of(context).pop(
                                _CreateAllianceData(
                                  _type,
                                  _targetId!,
                                  _name.text.trim(),
                                ),
                              ),
                        child: const Text('Создать'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _PickerMode { invite }

class _AllianceCountryPicker extends StatefulWidget {
  const _AllianceCountryPicker({
    required this.controller,
    required this.alliance,
    required this.title,
    required this.mode,
  });

  final GameController controller;
  final sim.Alliance alliance;
  final String title;
  final _PickerMode mode;

  @override
  State<_AllianceCountryPicker> createState() => _AllianceCountryPickerState();
}

class _AllianceCountryPickerState extends State<_AllianceCountryPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final state = widget.controller.state;
    final countries =
        state.countries.values
            .where((country) {
              if (widget.alliance.involves(country.id)) return false;
              final query = _query.trim().toLowerCase();
              if (query.isEmpty) return true;
              return country.name.toLowerCase().contains(query) ||
                  country.id.toLowerCase().contains(query);
            })
            .toList(growable: false)
          ..sort((a, b) {
            final ra = sim.relationBetween(state, state.playerCountryId, a.id);
            final rb = sim.relationBetween(state, state.playerCountryId, b.id);
            return rb.compareTo(ra);
          });

    final availableHeight = (MediaQuery.sizeOf(context).height * 0.58).clamp(
      240.0,
      400.0,
    );
    final dialogWidth = (MediaQuery.sizeOf(context).width - 48).clamp(
      280.0,
      460.0,
    );

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      title: Text(widget.title),
      content: SizedBox(
        width: dialogWidth,
        height: availableHeight,
        child: Column(
          children: [
            TextField(
              onChanged: (value) => setState(() => _query = value),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Найти страну',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: countries.isEmpty
                  ? Center(
                      child: Text(
                        'Подходящих стран нет.',
                        style: TextStyle(
                          color: AppColors.text.withValues(alpha: 0.5),
                          fontSize: 12,
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: countries.length,
                      itemBuilder: (context, index) {
                        final country = countries[index];
                        final relation = sim.relationBetween(
                          state,
                          state.playerCountryId,
                          country.id,
                        );
                        final block = widget.controller.allianceJoinBlock(
                          widget.alliance.id,
                          country.id,
                        );
                        final enabled = block == null;
                        return ListTile(
                          enabled: enabled,
                          dense: true,
                          leading: CountryFlag(
                            countryId: country.id,
                            width: 28,
                            height: 18,
                          ),
                          title: Text(country.name),
                          subtitle: Text(
                            'Отношения +$relation'
                            '${block == null ? '' : ' · ${block.toLowerCase()}'}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: enabled
                              ? null
                              : Icon(
                                  Icons.lock_outline,
                                  size: 16,
                                  color: AppColors.text.withValues(alpha: 0.38),
                                ),
                          onTap: enabled
                              ? () => Navigator.of(context).pop(country.id)
                              : null,
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Отмена'),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.45),
                fontSize: 11,
              ),
            ),
          ),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 12))),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => UiSectionTitle(text);
}

DateTime _dateForDay(int day) =>
    sim.WorldState.startDate.add(Duration(days: day));

const List<String> _months = [
  'января',
  'февраля',
  'марта',
  'апреля',
  'мая',
  'июня',
  'июля',
  'августа',
  'сентября',
  'октября',
  'ноября',
  'декабря',
];

String _formatDate(DateTime date) =>
    '${date.day} ${_months[date.month - 1]} ${date.year}';
