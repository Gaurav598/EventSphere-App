import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:frontend/core/api_client.dart';
import 'package:frontend/core/secure_storage.dart';
import 'package:frontend/core/websocket_service.dart';
import 'package:frontend/features/tickets/models/ticket.dart';
import 'package:frontend/features/tickets/services/ticket_service.dart';

class TicketProvider extends ChangeNotifier {
  final TicketService _ticketService;

  List<Ticket> _myTickets = [];
  bool _isLoading = false;
  String? _error;
  String? _lastErrorCode;
  Map<String, dynamic>? _lastRegistration;
  StreamSubscription? _wsSubscription;

  TicketProvider(this._ticketService) {
    _wsSubscription = WebSocketService().stream.listen((message) {
      final type = message['type'];
      if (type == 'REGISTRATION_UPDATE' ||
          type == 'EVENT_UPDATE' ||
          type == 'TICKET_READY') {
        refreshSilently();
      }
    });
  }

  @override
  void dispose() {
    _wsSubscription?.cancel();
    super.dispose();
  }

  List<Ticket> get myTickets => _myTickets;
  bool get isLoading => _isLoading;
  String? get error => _error;
  String? get lastErrorCode => _lastErrorCode;
  Map<String, dynamic>? get lastRegistration => _lastRegistration;

  /// Returns the user's registration for a specific event, if any.
  Ticket? registrationForEvent(String eventId) {
    for (final ticket in _myTickets) {
      if (ticket.eventId == eventId) return ticket;
    }
    return null;
  }

  /// Private events that the organizer has approved for this user.
  List<Ticket> get approvedPrivateRegistrations => _myTickets
      .where(
        (t) =>
            t.event != null &&
            t.event!.isPrivate &&
            !t.event!.isDeleted &&
            (t.status == 'confirmed' || t.status == 'checked_in'),
      )
      .toList();

  void clear() {
    _myTickets = [];
    _error = null;
    _lastErrorCode = null;
    _lastRegistration = null;
    notifyListeners();
  }

  Future<void> refreshSilently() async {
    try {
      final token = await SecureStorage.getToken();
      if (token == null || token.isEmpty) return;
      _myTickets = await _ticketService.getMyTickets();
      notifyListeners();
    } catch (_) {
      // Keep current state during transient background refresh failures.
    }
  }

  Future<void> fetchMyTickets() async {
    _setLoading(true);
    try {
      _myTickets = await _ticketService.getMyTickets();
    } catch (error) {
      _error = _message(error, 'Failed to load registrations');
      _lastErrorCode = _errorCode(error);
    } finally {
      _setLoading(false, clearError: false);
    }
  }

  Future<bool> register(String eventId, {String? inviteCode}) async {
    _setLoading(true);
    try {
      _lastRegistration = await _ticketService.registerForEvent(
        eventId,
        inviteCode: inviteCode?.trim().toUpperCase(),
      );
      _myTickets = await _ticketService.getMyTickets();
      return true;
    } catch (error) {
      _error = _message(error, 'Registration failed');
      _lastErrorCode = _errorCode(error);
      return false;
    } finally {
      _setLoading(false, clearError: false);
    }
  }

  Future<Ticket?> loadIssuedTicket(Ticket registration) async {
    _setLoading(true);
    try {
      final issued = await _ticketService.getIssuedTicket(registration.id);
      final complete = registration.withIssuedTicket(issued);
      await SecureStorage.cacheTicket(registration.id, complete.toJson());
      _replace(complete);
      return complete;
    } catch (error) {
      final serverRejectedTicket = error is DioException && error.response != null;
      final code = _errorCode(error);
      _lastErrorCode = code;
      if (serverRejectedTicket) {
        // Server authoritatively rejected the ticket (e.g., cancelled/removed).
        // Wipe any stale offline cache so old screenshots/copies aren't shown.
        if (code != 'TICKET_NOT_READY' && code != 'TICKET_FAILED') {
          await SecureStorage.removeCachedTicket(registration.id);
          await refreshSilently();
        }
        _error = _message(error, 'Ticket is not available');
        return null;
      }
      final cached = await SecureStorage.getCachedTicket(registration.id);
      if (cached != null) {
        final offline = Ticket.fromJson(cached);
        _replace(offline);
        _error =
            'Showing a downloaded ticket offline. Check-in still requires server validation.';
        return offline;
      }
      _error = _message(error, 'Ticket is not ready yet');
      return null;
    } finally {
      _setLoading(false, clearError: false);
    }
  }

  Future<bool> cancel(String registrationId) async {
    _setLoading(true);
    try {
      await _ticketService.cancelRegistration(registrationId);
      await SecureStorage.removeCachedTicket(registrationId);
      _myTickets = await _ticketService.getMyTickets();
      return true;
    } catch (error) {
      _error = _message(error, 'Cancellation failed');
      _lastErrorCode = _errorCode(error);
      return false;
    } finally {
      _setLoading(false, clearError: false);
    }
  }

  Future<bool> retryTicket(String registrationId) async {
    _setLoading(true);
    try {
      await _ticketService.retryTicket(registrationId);
      await fetchMyTickets();
      return true;
    } catch (error) {
      _error = _message(error, 'Could not retry ticket generation');
      _lastErrorCode = _errorCode(error);
      return false;
    } finally {
      _setLoading(false, clearError: false);
    }
  }

  void _replace(Ticket ticket) {
    final index = _myTickets.indexWhere((item) => item.id == ticket.id);
    if (index >= 0) _myTickets[index] = ticket;
  }

  String _message(Object error, String fallback) {
    if (error is DioException && error.error is ApiException) {
      return (error.error as ApiException).message;
    }
    if (error is ApiException) return error.message;
    return fallback;
  }

  String? _errorCode(Object error) {
    if (error is DioException && error.error is ApiException) {
      return (error.error as ApiException).code;
    }
    if (error is ApiException) return error.code;
    return null;
  }

  void _setLoading(bool value, {bool clearError = true}) {
    _isLoading = value;
    if (clearError) {
      _error = null;
      _lastErrorCode = null;
    }
    notifyListeners();
  }
}
