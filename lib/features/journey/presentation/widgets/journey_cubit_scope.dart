import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../di/journey_cubit_factory.dart';
import '../../domain/repositories/journey_repository.dart';
import '../../domain/services/journey_derived.dart';
import '../state/journey_cubit.dart';

/// Creates one Journey cubit per page and per signed-in uid.
///
/// When no [uid] is supplied it resolves the current user and listens to auth
/// changes, so signing out or switching users replaces the cubit (and its
/// state) instead of leaking the previous user's data.
class JourneyCubitScope extends StatefulWidget {
  const JourneyCubitScope({
    super.key,
    this.uid,
    this.repository,
    this.clock,
    required this.builder,
  });

  final String? uid;
  final JourneyRepository? repository;
  final JourneyClock? clock;
  final WidgetBuilder builder;

  @override
  State<JourneyCubitScope> createState() => _JourneyCubitScopeState();
}

class _JourneyCubitScopeState extends State<JourneyCubitScope> {
  String? _uid;
  int _generation = 0;
  StreamSubscription<String?>? _uidSubscription;

  @override
  void initState() {
    super.initState();
    _uid = widget.uid ?? JourneyCubitFactory.resolveUid();
    if (widget.uid == null) {
      _uidSubscription = JourneyCubitFactory.watchUid().listen((uid) {
        if (!mounted || uid == _uid) return;
        // Signing out is a uid change too: drop the previous user's fake data
        // so it cannot be seen again by the next account.
        if (uid == null) JourneyCubitFactory.reset();
        setState(() {
          _uid = uid;
          _generation++;
        });
      });
    }
  }

  @override
  void didUpdateWidget(covariant JourneyCubitScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.uid != oldWidget.uid) {
      _uid = widget.uid ?? JourneyCubitFactory.resolveUid();
      _generation++;
    } else if (!identical(widget.repository, oldWidget.repository)) {
      // A different repository means a different data source (e.g. tests or a
      // future Firestore swap). Recreate the cubit instead of keeping the old
      // stream subscriptions.
      _generation++;
    }
  }

  @override
  void dispose() {
    _uidSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<JourneyCubit>(
      key: ValueKey('${_uid ?? 'journey-unauthenticated'}-$_generation'),
      create: (_) {
        final uid = _uid;
        if (uid == null || uid.isEmpty) {
          return JourneyCubit.unauthenticated(clock: widget.clock);
        }
        return JourneyCubitFactory.create(
          uid: uid,
          repository: widget.repository,
          clock: widget.clock,
        );
      },
      child: Builder(builder: widget.builder),
    );
  }
}
