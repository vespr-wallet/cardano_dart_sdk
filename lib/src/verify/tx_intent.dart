import "package:cardano_dart_types/cardano_dart_types.dart";

/// What an app-built flow asked the server to build. `TxVerifier` refuses everything a transaction does beyond it.
///
/// Every certificate and withdrawal declared here is for the wallet's own stake credential: there is no way to declare
/// one for someone else's.
final class TxIntent {
  const TxIntent({
    required this.payments,
    required this.certificates,
    required this.optionalCertificates,
    required this.withdrawal,
  });

  /// Each paid by its own output, see [TxIntentPayment]. Every other output must go to the wallet's receive address.
  final List<TxIntentPayment> payments;

  /// Each must be in the transaction exactly once.
  final List<TxIntentCertificate> certificates;

  /// Each may be in the transaction at most once, for certificates the server adds only when needed (the stake
  /// registration of an unregistered wallet, the vote delegation to Always Abstain of a wallet with no DRep).
  final List<TxIntentCertificate> optionalCertificates;
  final TxIntentWithdrawal withdrawal;
}

/// A payment the user asked for.
///
/// Paid by an output to exactly [address] with exactly [tokens] and exactly [lovelace]. When [lovelace] is below the
/// output's min-ADA, the output carries from its min-ADA up to `TxLimits.paymentMinAdaSlackLovelace` more instead.
final class TxIntentPayment {
  const TxIntentPayment({required this.address, required this.lovelace, required this.tokens});

  final CardanoAddress address;
  final BigInt lovelace;

  /// By unit: the policy id hex followed by the asset name hex. A missing unit is the same as a quantity of 0.
  final Map<String, BigInt> tokens;
}

/// A certificate a flow declares, always for the wallet's own stake credential.
///
/// A combined Conway certificate counts as its parts: a stake registration and delegation (`reg_deleg_cert`) needs a
/// declared [TxIntentStakeRegistration] and a declared [TxIntentPoolDelegation].
sealed class TxIntentCertificate {
  const TxIntentCertificate();
}

/// Registers the stake credential, as a pre-Conway or a Conway (with deposit) certificate.
final class TxIntentStakeRegistration extends TxIntentCertificate {
  const TxIntentStakeRegistration();
}

/// Deregisters the stake credential, as a pre-Conway or a Conway (with refund) certificate.
final class TxIntentStakeDeregistration extends TxIntentCertificate {
  const TxIntentStakeDeregistration();
}

/// Delegates the stake to [pool].
final class TxIntentPoolDelegation extends TxIntentCertificate {
  const TxIntentPoolDelegation({required this.pool});

  final StakePoolId pool;
}

/// Delegates the vote to [dRep], which may be [Drep_Abstain] or [Drep_NoConfidence].
final class TxIntentVoteDelegation extends TxIntentCertificate {
  const TxIntentVoteDelegation({required this.dRep});

  final Drep dRep;
}

/// The withdrawal of the wallet's own rewards a flow declares. A withdrawal from any other reward account is always
/// refused.
sealed class TxIntentWithdrawal {
  const TxIntentWithdrawal();
}

/// No withdrawal.
final class TxIntentNoWithdrawal extends TxIntentWithdrawal {
  const TxIntentNoWithdrawal();
}

/// The wallet's whole reward balance, if the server withdraws it: present or not, any amount (the ledger accepts only
/// the full balance, so the amount can't be less than the rewards).
final class TxIntentAllOwnRewardsIfAny extends TxIntentWithdrawal {
  const TxIntentAllOwnRewardsIfAny();
}

/// Exactly [lovelace] of the wallet's rewards, which must be withdrawn.
final class TxIntentOwnRewards extends TxIntentWithdrawal {
  const TxIntentOwnRewards({required this.lovelace});

  final BigInt lovelace;
}
