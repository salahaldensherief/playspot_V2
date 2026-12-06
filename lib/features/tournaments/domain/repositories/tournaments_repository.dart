import 'package:dartz/dartz.dart';
import 'package:image_picker/image_picker.dart';
import 'package:playspot/core/error/failures.dart';
import 'package:playspot/core/models/paginated_response.dart';
import 'package:playspot/features/tournaments/domain/entities/tournament_entity.dart';
import 'package:playspot/features/tournaments/domain/entities/user_tournament_participation_entity.dart';

abstract class TournamentsRepository {
  Future<Either<Failure, List<TournamentEntity>>> getTournaments({
    String? game,
    String? cityId,
    String? statusFilter,
    String? searchQuery,
    double? latitude,
    double? longitude,
    String? loungeId,
  });

  Future<Either<Failure, TournamentEntity>> getTournamentById(
    String tournamentId,
  );

  Future<Either<Failure, List<TournamentPrizeEntity>>> getTournamentPrizes(
    String tournamentId,
  );

  Future<Either<Failure, List<TournamentMatchEntity>>> getTournamentMatches(
    String tournamentId,
  );

  Future<Either<Failure, TournamentMatchEntity?>> getMatchById(
    String tournamentId,
    String matchId,
  );

  Future<Either<Failure, TournamentParticipantEntity?>> getUserParticipant(
    String tournamentId,
    String userId,
  );

  Future<Either<Failure, TournamentParticipantEntity?>> registerForTournament(
    String tournamentId,
  );

  Future<Either<Failure, TournamentParticipantEntity?>>
  submitTournamentPayment({
    required String participantId,
    required String tournamentId,
    required String userId,
    required double amount,
    required String paymentMethod,
    required XFile receiptFile,
  });

  Future<Either<Failure, TournamentParticipantEntity?>> checkInParticipant(
    String participantId,
  );

  Future<Either<Failure, void>> submitMatchResult({
    required String matchId,
    required String tournamentId,
    required int player1Score,
    required int player2Score,
    XFile? proofFile,
  });

  Future<Either<Failure, void>> confirmMatchResult(String matchId);

  Future<Either<Failure, void>> disputeMatchResult({
    required String matchId,
    required String disputeReason,
  });

  Stream<List<TournamentMatchEntity>> watchTournamentMatches(
    String tournamentId,
  );

  Future<Either<Failure, PaginatedResponse<Map<String, dynamic>>>>
  getTournamentAuditLogsPage({
    required String tournamentId,
    int page = 1,
    int pageSize = 50,
  });

  Future<Either<Failure, TournamentParticipantEntity?>> withdrawFromTournament(
    String participantId, {
    String? tournamentId,
  });

  Future<Either<Failure, List<UserTournamentParticipationEntity>>>
  getUserTournamentHistory(String userId);

  Future<Either<Failure, TournamentEntity?>> getHomeTournament();

  Future<Either<Failure, UserTournamentParticipationEntity?>>
  getMyActiveTournament();

  Future<void> updateFcmToken(String token);
}
