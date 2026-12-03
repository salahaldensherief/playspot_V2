import 'package:dartz/dartz.dart';
import 'package:image_picker/image_picker.dart';
import 'package:playspot/core/error/failures.dart';
import 'package:playspot/core/models/paginated_response.dart';
import 'package:playspot/core/utils/repository_helper.dart';
import 'package:playspot/features/tournaments/domain/entities/tournament_entity.dart';
import 'package:playspot/features/tournaments/domain/entities/user_tournament_participation_entity.dart';
import 'package:playspot/features/tournaments/data/models/user_tournament_participation_model.dart';
import 'package:playspot/features/tournaments/domain/repositories/tournaments_repository.dart';
import 'package:playspot/features/tournaments/data/datasources/remote/tournaments_remote_data_source.dart';

class TournamentsRepositoryImpl
    with RepositoryHelper
    implements TournamentsRepository {
  final TournamentsRemoteDataSource _remoteDataSource;

  TournamentsRepositoryImpl(this._remoteDataSource);

  @override
  Future<Either<Failure, List<TournamentEntity>>> getTournaments({
    String? game,
    String? cityId,
    String? statusFilter,
    String? searchQuery,
    double? latitude,
    double? longitude,
    String? loungeId,
  }) {
    return callRepository(
      () => _remoteDataSource.getTournaments(
        game: game,
        cityId: cityId,
        statusFilter: statusFilter,
        searchQuery: searchQuery,
        latitude: latitude,
        longitude: longitude,
        loungeId: loungeId,
      ),
    );
  }

  @override
  Future<Either<Failure, TournamentEntity>> getTournamentById(
    String tournamentId,
  ) {
    return callRepository(
      () => _remoteDataSource.getTournamentById(tournamentId),
    );
  }

  @override
  Future<Either<Failure, List<TournamentPrizeEntity>>> getTournamentPrizes(
    String tournamentId,
  ) {
    return callRepository(
      () => _remoteDataSource.getTournamentPrizes(tournamentId),
    );
  }

  @override
  Future<Either<Failure, List<TournamentMatchEntity>>> getTournamentMatches(
    String tournamentId,
  ) {
    return callRepository(
      () => _remoteDataSource.getTournamentMatches(tournamentId),
    );
  }

  @override
  Future<Either<Failure, TournamentMatchEntity?>> getMatchById(
    String tournamentId,
    String matchId,
  ) {
    return callRepository(
      () => _remoteDataSource.getMatchById(tournamentId, matchId),
    );
  }

  @override
  Future<Either<Failure, TournamentParticipantEntity?>> getUserParticipant(
    String tournamentId,
    String userId,
  ) {
    return callRepository(
      () => _remoteDataSource.getUserParticipant(tournamentId, userId),
    );
  }

  @override
  Future<Either<Failure, TournamentParticipantEntity?>> registerForTournament(
    String tournamentId,
  ) {
    return callRepository(
      () => _remoteDataSource.registerForTournament(tournamentId),
    );
  }

  @override
  Future<Either<Failure, TournamentParticipantEntity?>>
  submitTournamentPayment({
    required String participantId,
    required String tournamentId,
    required String userId,
    required double amount,
    required String paymentMethod,
    required XFile receiptFile,
  }) {
    return callRepository(
      () => _remoteDataSource.submitTournamentPayment(
        participantId: participantId,
        tournamentId: tournamentId,
        userId: userId,
        amount: amount,
        paymentMethod: paymentMethod,
        receiptFile: receiptFile,
      ),
    );
  }

  @override
  Future<Either<Failure, TournamentParticipantEntity?>> checkInParticipant(
    String participantId,
  ) {
    return callRepository(
      () => _remoteDataSource.checkInParticipant(participantId),
    );
  }

  @override
  Future<Either<Failure, void>> submitMatchResult({
    required String matchId,
    required String tournamentId,
    required int player1Score,
    required int player2Score,
    XFile? proofFile,
  }) {
    return callRepository(
      () => _remoteDataSource.submitMatchResult(
        matchId: matchId,
        tournamentId: tournamentId,
        player1Score: player1Score,
        player2Score: player2Score,
        proofFile: proofFile,
      ),
    );
  }

  @override
  Future<Either<Failure, void>> confirmMatchResult(String matchId) {
    return callRepository(() => _remoteDataSource.confirmMatchResult(matchId));
  }

  @override
  Future<Either<Failure, void>> disputeMatchResult({
    required String matchId,
    required String disputeReason,
  }) {
    return callRepository(
      () => _remoteDataSource.disputeMatchResult(
        matchId: matchId,
        disputeReason: disputeReason,
      ),
    );
  }

  @override
  Stream<List<TournamentMatchEntity>> watchTournamentMatches(
    String tournamentId,
  ) {
    return _remoteDataSource.watchTournamentMatches(tournamentId);
  }

  @override
  Future<Either<Failure, PaginatedResponse<Map<String, dynamic>>>>
  getTournamentAuditLogsPage({
    required String tournamentId,
    int page = 1,
    int pageSize = 50,
  }) {
    return callRepository(
      () => _remoteDataSource.getTournamentAuditLogsPage(
        tournamentId: tournamentId,
        page: page,
        pageSize: pageSize,
      ),
    );
  }

  @override
  Future<Either<Failure, TournamentParticipantEntity?>> withdrawFromTournament(
    String participantId, {
    String? tournamentId,
  }) {
    return callRepository(
      () => _remoteDataSource.withdrawFromTournament(
        participantId,
        tournamentId: tournamentId,
      ),
    );
  }

  @override
  Future<Either<Failure, List<UserTournamentParticipationEntity>>>
  getUserTournamentHistory(String userId) {
    return callRepository(() async {
      final list = await _remoteDataSource.getUserTournamentHistory(userId);
      return list
          .map((json) => UserTournamentParticipationModel.fromJson(json))
          .toList();
    });
  }

  @override
  Future<Either<Failure, TournamentEntity?>> getHomeTournament() {
    return callRepository(() => _remoteDataSource.getHomeTournament());
  }

  @override
  Future<Either<Failure, UserTournamentParticipationEntity?>>
  getMyActiveTournament() {
    return callRepository(() => _remoteDataSource.getMyActiveTournament());
  }

  @override
  Future<void> updateFcmToken(String token) {
    return _remoteDataSource.updateFcmToken(token);
  }
}
