part of '../../app.dart';

/// Overlay surface that floats above the basemap: near-white by day, a lifted
/// tone at night so it separates from the dark map.
Color _floatingSurface(ColorScheme scheme) =>
    scheme.brightness == Brightness.dark
    ? scheme.surfaceContainerHigh
    : scheme.surfaceContainerLowest;

final _pill = FilledButton.styleFrom(
  shape: const StadiumBorder(),
  minimumSize: const Size(48, 48),
  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
);
final _pillOutlined = OutlinedButton.styleFrom(
  shape: const StadiumBorder(),
  minimumSize: const Size(48, 48),
  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
);

extension _MapScreen on _UserShellState {
  Widget _map(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final signs = c.mapSigns;
    final selected = signs.any((s) => s.id == c.selectedSign?.id)
        ? c.selectedSign
        : null;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final summaryState =
        selected == null && c.route == null && !_driving.driving;
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          bottom: _mapBottomInset,
          child: widget.mapBuilder(
            context,
            MapScene(
              center: c.center,
              signs: signs,
              selectedSignId: selected?.id,
              route: c.route?.geometry ?? const [],
              routeFitRevision: c.routeFitRevision,
              routeProgress: _driving.driving ? _journeyProgress : null,
              headingUp: _headingUp,
              userLocation: c.signedIn ? _driving.fix : null,
              userLocationStale: !_driving.fresh,
              followUser:
                  _driving.driving && _driving.following && _driving.fresh,
              followRevision: _driving.followRevision,
              onUserGesture: _driving.browse,
              onSign: (sign) {
                if (_driving.driving) _driving.browse();
                c.selectSign(sign);
              },
              onIdle: (point) {
                if (_driving.driving && _driving.following) return;
                if ((point.latitude - c.center.latitude).abs() > .0001 ||
                    (point.longitude - c.center.longitude).abs() > .0001) {
                  c.moveCenter(point);
                  unawaited(c.refreshNearby());
                }
              },
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _driving.driving
                    ? _drivingHeader(context)
                    : [
                        _searchBar(context),
                        if (c.places.isNotEmpty) _placeResults(context),
                        if (c.signedIn &&
                            c.places.isEmpty &&
                            !keyboardOpen &&
                            c.route == null &&
                            selected == null)
                          _categoryChips(context),
                        if (c.mapError != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Material(
                              elevation: 2,
                              color: scheme.errorContainer,
                              borderRadius: BorderRadius.circular(16),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.error_outline,
                                      color: scheme.onErrorContainer,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        c.mapError!,
                                        style: TextStyle(
                                          color: scheme.onErrorContainer,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
              ),
            ),
          ),
        ),
        if (!keyboardOpen && c.places.isEmpty)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  // Clear of the map attribution, which sits just above the sheet.
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 44),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: !_driving.driving
                        ? FloatingActionButton(
                            heroTag: null,
                            tooltip: 'Vị trí của tôi',
                            backgroundColor: _floatingSurface(scheme),
                            foregroundColor: scheme.primary,
                            elevation: 3,
                            shape: const CircleBorder(),
                            onPressed: c.signedIn ? _gps : _account,
                            child: const Icon(Icons.my_location),
                          )
                        : !_driving.following
                        ? FilledButton.icon(
                            style: _pill,
                            onPressed: _driving.follow,
                            icon: const Icon(Icons.navigation),
                            label: const Text('Theo dõi lại'),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
                _SizeReporter(
                  onHeight: (height) {
                    // Only the resting summary sets the map's visible bottom; a
                    // taller detail sheet overlays the map instead of resizing it.
                    if (!summaryState) return;
                    final inset = math.max(0.0, height - 24);
                    if ((inset - _mapBottomInset).abs() > 1) {
                      _setMapBottomInset(inset);
                    }
                  },
                  child: _sheet(context, selected),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _searchBar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    void submit() {
      if (c.signedIn) {
        unawaited(c.search(_query.text));
      } else {
        unawaited(_account());
      }
    }

    return Material(
      key: const ValueKey('map-search'),
      elevation: 3,
      shadowColor: Colors.black54,
      color: _floatingSurface(scheme),
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          const SizedBox(width: 6),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Icon(Icons.search, color: scheme.onSurfaceVariant),
          ),
          Expanded(
            child: TextField(
              controller: _query,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => submit(),
              decoration: const InputDecoration(
                hintText: 'Bạn muốn đi đâu?',
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _query,
            builder: (context, value, _) => c.mapBusy
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : value.text.trim().isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: 'Tìm điểm đến',
                    onPressed: submit,
                    icon: Icon(Icons.arrow_forward, color: scheme.primary),
                  ),
          ),
          if (c.signedIn)
            IconButton(
              tooltip: 'Phạm vi tìm biển',
              onPressed: _mapOptions,
              icon: Icon(Icons.tune, color: scheme.onSurfaceVariant),
            ),
          IconButton(
            tooltip: 'Tài khoản',
            onPressed: _account,
            icon: c.signedIn
                ? ExcludeSemantics(
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: scheme.primary,
                      foregroundColor: scheme.onPrimary,
                      child: Text(
                        c.user!.username.isEmpty
                            ? '?'
                            : c.user!.username.characters.first.toUpperCase(),
                        style: Theme.of(context).textTheme.labelLarge
                            ?.copyWith(color: scheme.onPrimary),
                      ),
                    ),
                  )
                : Icon(
                    Icons.account_circle_outlined,
                    size: 32,
                    color: scheme.onSurfaceVariant,
                  ),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  Widget _placeResults(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        elevation: 3,
        shadowColor: Colors.black54,
        color: _floatingSurface(scheme),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 280),
          child: ListView.separated(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 6),
            itemCount: c.places.length,
            separatorBuilder: (_, _) =>
                const Divider(height: 1, indent: 72, endIndent: 16),
            itemBuilder: (context, i) {
              final place = c.places[i];
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                leading: CircleAvatar(
                  radius: 18,
                  backgroundColor: scheme.surfaceContainerHigh,
                  foregroundColor: scheme.onSurfaceVariant,
                  child: const Icon(Icons.place_outlined, size: 20),
                ),
                title: Text(
                  place.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Icon(Icons.directions, color: scheme.primary),
                onTap: () {
                  FocusScope.of(context).unfocus();
                  unawaited(c.routeTo(place));
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _categoryChips(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Map-overlay filter shortcuts styled as chips. They act as buttons (each
    // opens the sign list), so they use a button for correct semantics.
    Widget chip(String label, IconData icon, String filter) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          elevation: 2,
          shadowColor: Colors.black45,
          backgroundColor: _floatingSurface(scheme),
          foregroundColor: scheme.onSurface,
          iconColor: scheme.onSurfaceVariant,
          shape: const StadiumBorder(),
          minimumSize: const Size(48, 40),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          textStyle: Theme.of(context).textTheme.labelLarge,
        ),
        onPressed: () => _signList(filter: filter),
        icon: Icon(icon, size: 18),
        label: Text(label),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SizedBox(
        height: 48,
        child: ListView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          children: [
            chip('Danh sách biển', Icons.format_list_bulleted, 'all'),
            chip('Tốc độ', Icons.speed, 'speed'),
            chip('Cần xác nhận', Icons.update, 'confirm'),
          ],
        ),
      ),
    );
  }

  List<Widget> _drivingHeader(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return [
      Material(
        elevation: 3,
        shadowColor: Colors.black54,
        color: _floatingSurface(scheme),
        borderRadius: BorderRadius.circular(28),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
          child: Row(
            children: [
              Icon(
                _driving.fresh ? Icons.gps_fixed : Icons.gps_not_fixed,
                color: _driving.fresh ? scheme.primary : scheme.error,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _driving.busy
                      ? 'Đang tìm vị trí GPS…'
                      : _driving.error ??
                            (!_driving.fresh
                                ? 'GPS chưa cập nhật. Vị trí hiển thị là lần cuối.'
                                : _offRoute
                                ? 'Bạn đang ngoài tuyến. Chưa tính lại tuyến.'
                                : 'GPS${_driving.fix?.accuracy == null ? '' : ' · ±${_driving.fix!.accuracy!.round()} m'}'),
                ),
              ),
              if (!_driving.fresh && !_driving.busy)
                TextButton(
                  onPressed: () => _driving.resume(),
                  child: const Text('Thử lại'),
                ),
              Semantics(
                label: _headingUp ? 'Bắc ở trên' : 'Theo hướng xe',
                container: true,
                button: true,
                onTap: _toggleHeading,
                excludeSemantics: true,
                child: Tooltip(
                  message: _headingUp ? 'Bắc ở trên' : 'Theo hướng xe',
                  excludeFromSemantics: true,
                  child: IconButton(
                    onPressed: _toggleHeading,
                    icon: Icon(
                      _headingUp
                          ? Icons.explore_outlined
                          : Icons.navigation_outlined,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      if (_driving.fresh &&
          !_offRoute &&
          !c.routeSignsBusy &&
          c.routeSignsError == null &&
          _journeyProgress != null)
        _upcomingSign(context),
    ];
  }

  Widget _sheet(BuildContext context, Sign? selected) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      elevation: 3,
      shadowColor: Colors.black54,
      color: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              key: const ValueKey('map-sheet-handle'),
              margin: const EdgeInsets.only(top: 10, bottom: 6),
              width: 32,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.onSurfaceVariant.withValues(alpha: .4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .45,
            ),
            child: SingleChildScrollView(
              // A sign detail has its own viewport and accessible hit targets.
              key: ValueKey(selected?.id),
              padding: const EdgeInsets.fromLTRB(20, 4, 12, 16),
              child: !c.signedIn
                  ? _signedOutSummary(context)
                  : selected != null
                  ? _selectedSign(context, selected)
                  : c.route != null
                  ? _routeSummary(context)
                  : _nearbySummary(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _signedOutSummary(BuildContext context) => Row(
    children: [
      const Expanded(child: Text('Đăng nhập để xem biển quanh đây')),
      const SizedBox(width: 12),
      FilledButton.tonal(
        style: FilledButton.styleFrom(
          shape: const StadiumBorder(),
          minimumSize: const Size(48, 48),
        ),
        onPressed: _account,
        child: const Text('Đăng nhập'),
      ),
      const SizedBox(width: 8),
    ],
  );

  Widget _nearbySummary(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Biển báo quanh đây', style: text.titleLarge),
              const SizedBox(height: 2),
              Text(
                c.mapBusy
                    ? 'Đang tìm biển…'
                    : '${c.nearbyTotal} biển · Bán kính ${c.radius} m',
                style: text.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Tải lại biển',
          onPressed: c.mapBusy ? null : () => c.refreshNearby(),
          icon: const Icon(Icons.refresh),
        ),
      ],
    );
  }

  Widget _signArtwork(Sign sign, {double size = 56, Key? key}) {
    final image = _signIcons.putIfAbsent(
      '${sign.code}:${sign.name}',
      () => renderSignIcon(sign.code, name: sign.name),
    );
    return SizedBox(
      key: key,
      width: size,
      height: size,
      child: FutureBuilder<Uint8List>(
        future: image,
        builder: (context, snapshot) => snapshot.hasData
            ? Image.memory(
                snapshot.data!,
                fit: BoxFit.contain,
                semanticLabel: sign.name,
              )
            : Icon(Icons.traffic_outlined, size: size * .7),
      ),
    );
  }

  Widget _selectedSign(BuildContext context, Sign sign) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final review = sign.needsConfirmation;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _signArtwork(sign, key: const ValueKey('selected-sign-artwork')),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(sign.name, style: text.titleLarge),
                  const SizedBox(height: 2),
                  Text(
                    sign.code,
                    style: text.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Đóng chi tiết',
              onPressed: () => c.selectSign(null),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Icon(
              review ? Icons.update : Icons.verified_outlined,
              size: 18,
              color: review ? scheme.tertiary : scheme.primary,
            ),
            const SizedBox(width: 6),
            Text(
              review ? 'Cần xác nhận lại' : 'Đã được duyệt',
              style: text.labelLarge?.copyWith(
                color: review ? scheme.tertiary : scheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              style: _pill,
              onPressed: () => _report(sign),
              icon: const Icon(Icons.flag_outlined),
              label: const Text('Báo cáo / xác nhận'),
            ),
            if (c.route != null)
              OutlinedButton.icon(
                style: _pillOutlined,
                onPressed: () {
                  c.selectSign(null);
                  c.showRoute();
                },
                icon: const Icon(Icons.route),
                label: const Text('Quay lại tuyến đã chọn'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ReviewedSignPhoto(
            api: c.api,
            signId: sign.id,
            sessionKey: '${c.user?.id}:${identityHashCode(c.user)}',
          ),
        ),
      ],
    );
  }

  Widget _routeSummary(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final supporting = text.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: scheme.primaryContainer,
              foregroundColor: scheme.onPrimaryContainer,
              child: const Icon(Icons.directions_car),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                c.routeDestination == null
                    ? 'Tuyến đã chọn'
                    : 'Đến ${c.routeDestination!.name}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.titleMedium,
              ),
            ),
            IconButton(
              tooltip: 'Xóa tuyến',
              onPressed: () {
                _stopDrive();
                c.clearRoute();
              },
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          _driving.driving &&
                  _driving.fresh &&
                  !_offRoute &&
                  _journeyProgress != null
              ? 'Còn khoảng ${(_journeyProgress!.remainingMeters / 1000).toStringAsFixed(1)} km'
              : '${(c.route!.distance / 1000).toStringAsFixed(1)} km · ${(c.route!.duration / 60).ceil()} phút',
          style: text.titleLarge?.copyWith(color: scheme.primary),
        ),
        Text(
          !_driving.driving
              ? 'Xem trước tuyến'
              : _driving.fresh && !_offRoute && _journeyProgress != null
              ? 'Khoảng cách dọc tuyến đã chọn'
              : 'Toàn tuyến · Ước tính ban đầu',
          style: supporting,
        ),
        Text(
          '${c.route!.signs.length} biển gần tuyến · hành lang ${c.routeAppliedCorridor ?? c.corridor} m',
          style: supporting,
        ),
        if (!_driving.driving &&
            c.userLocation?.usableAt(DateTime.now()) != true)
          Text(
            'Điểm xuất phát đang là điểm xem trên bản đồ. Bắt đầu sẽ dùng GPS.',
            style: supporting,
          ),
        if (!_driving.driving && _driving.error != null)
          Text(_driving.error!, style: TextStyle(color: scheme.error)),
        if (c.routeSignsBusy) ...[
          const SizedBox(height: 8),
          const LinearProgressIndicator(),
          const Text('Đang cập nhật biển trên tuyến…'),
        ],
        if (c.routeSignsError != null) ...[
          Text(
            'Chưa cập nhật hành lang ${c.corridor} m: ${c.routeSignsError}',
            style: TextStyle(color: scheme.error),
          ),
          TextButton(
            onPressed: c.refreshRouteSigns,
            child: const Text('Thử lại biển trên tuyến'),
          ),
        ],
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _driving.driving
                ? OutlinedButton.icon(
                    style: _pillOutlined,
                    onPressed: _stopDrive,
                    icon: const Icon(Icons.stop_circle_outlined),
                    label: const Text('Kết thúc'),
                  )
                : FilledButton.icon(
                    style: _pill,
                    onPressed: _startingDrive ? null : _startDrive,
                    icon: const Icon(Icons.navigation),
                    label: const Text('Bắt đầu'),
                  ),
            OutlinedButton.icon(
              style: _pillOutlined,
              onPressed: _showWholeRoute,
              icon: const Icon(Icons.zoom_out_map),
              label: const Text('Xem toàn tuyến'),
            ),
            OutlinedButton.icon(
              style: _pillOutlined,
              onPressed: _signList,
              icon: const Icon(Icons.list),
              label: const Text('Biển trên tuyến'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _upcomingSign(BuildContext context) {
    final upcoming = _journeyProgress!.upcoming(c.route?.signs ?? const []);
    if (upcoming == null) return const SizedBox.shrink();
    final sign = upcoming.sign;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        key: const ValueKey('upcoming-sign'),
        elevation: 3,
        shadowColor: Colors.black54,
        color: _floatingSurface(scheme),
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              _signArtwork(sign),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      upcoming.meters < 1000
                          ? '${(upcoming.meters / 10).round() * 10} m phía trước'
                          : '${(upcoming.meters / 1000).toStringAsFixed(1)} km phía trước',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      sign.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      sign.needsConfirmation
                          ? 'Biển gần tuyến · cần xác nhận lại'
                          : 'Biển gần tuyến · kiểm tra chiều/làn',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Reports its child's laid-out height so the map can keep its visible area
/// (and attribution) above the resting bottom sheet.
class _SizeReporter extends SingleChildRenderObjectWidget {
  const _SizeReporter({required this.onHeight, required super.child});
  final ValueChanged<double> onHeight;
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSizeReporter(onHeight);
  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSizeReporter renderObject,
  ) => renderObject.onHeight = onHeight;
}

class _RenderSizeReporter extends RenderProxyBox {
  _RenderSizeReporter(this.onHeight);
  ValueChanged<double> onHeight;
  @override
  void performLayout() {
    super.performLayout();
    final height = size.height;
    WidgetsBinding.instance.addPostFrameCallback((_) => onHeight(height));
  }
}
