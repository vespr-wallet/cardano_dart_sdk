import "dart:math";

import "package:cardano_dart_types/cardano_dart_types.dart";
import "package:collection/collection.dart";
import "package:meta/meta.dart";

import "tx_intent.dart";

/// The limits an app-built transaction must stay within. Each server twin is in vending-machine's `txGuard.ts`; a
/// change to either side names the other.
final class TxLimits {
  const TxLimits({
    required this.maxTtlAhead,
    this.maxFeeLovelace = appBuiltMaxFeeLovelace,
    this.coinsPerUtxoByte = defaultCoinsPerUtxoByte,
  });

  /// Server twin: `BUILD_MAX_FEE_LOVELACE`. A fee at the limit passes.
  static const int appBuiltMaxFeeLovelace = 2000000;

  /// How far above its min-ADA an output may pay a payment requested below its min-ADA. Server twin:
  /// `PAYMENT_MIN_ADA_SLACK_LOVELACE` (user decision 2026-12-19).
  static const int paymentMinAdaSlackLovelace = 5000000;

  /// The protocol's `coinsPerUTxOByte` on mainnet, preprod and preview. If the protocol raises it, a payment requested
  /// below its new min-ADA is refused until this is raised too: never more is accepted.
  static const int defaultCoinsPerUtxoByte = 4310;

  /// How far past the current slot the transaction's TTL may be. The app passes it (from remote config); there is
  /// deliberately no default here.
  final Duration maxTtlAhead;
  final int maxFeeLovelace;
  final int coinsPerUtxoByte;
}

sealed class TxVerdict {
  const TxVerdict();
}

/// The transaction does what its intent declares and nothing else.
final class TxVerified extends TxVerdict {
  const TxVerified();
}

/// The transaction breaks its intent or the limits, in every way listed.
final class TxRefused extends TxVerdict {
  const TxRefused({required this.violations});

  final List<TxViolation> violations;
}

@immutable
final class TxViolation {
  const TxViolation({required this.kind, required this.txIndex, required this.index});

  final TxViolationKind kind;

  /// The transaction's index in a bundle, 0 for [TxVerifier.verify].
  final int txIndex;

  /// What [kind] is about: the index of the payment, the output, the certificate (or for
  /// [TxViolationKind.certificateMissing] the declared one) or the withdrawal. Null for the transaction as a whole.
  final int? index;

  @override
  bool operator ==(Object other) =>
      other is TxViolation && other.kind == kind && other.txIndex == txIndex && other.index == index;

  @override
  int get hashCode => Object.hash(kind, txIndex, index);

  @override
  String toString() => "TxViolation(${kind.wireName}, tx $txIndex, index $index)";
}

/// Why a transaction is refused. [wireName] is stable, for error reports.
enum TxViolationKind {
  /// No output pays a declared payment exactly (each payment needs its own output).
  paymentNotPaid("payment_not_paid"),

  /// An output that pays no declared payment goes somewhere other than the wallet's receive address.
  outputNotOwn("output_not_own"),

  /// An output carries a datum or a reference script.
  outputDatumOrScriptRef("output_datum_or_script_ref"),
  collateralReturnNotOwn("collateral_return_not_own"),

  /// The collateral return carries a datum or a reference script.
  collateralReturnDatumOrScriptRef("collateral_return_datum_or_script_ref"),
  feeOverLimit("fee_over_limit"),
  ttlMissing("ttl_missing"),
  ttlTooFar("ttl_too_far"),

  /// The body's network id isn't the receive address's network.
  wrongNetwork("wrong_network"),

  /// A certificate for someone else's credential, or a pool certificate.
  certificateForeign("certificate_foreign"),

  /// A certificate for the wallet's credential the intent doesn't declare (or declares fewer times).
  certificateNotDeclared("certificate_not_declared"),

  /// A certificate the intent requires isn't in the transaction.
  certificateMissing("certificate_missing"),

  /// A withdrawal from a reward account other than the wallet's.
  withdrawalForeign("withdrawal_foreign"),

  /// A withdrawal of the wallet's rewards the intent doesn't declare, or of another amount.
  withdrawalNotDeclared("withdrawal_not_declared"),

  /// The intent requires a withdrawal of the wallet's rewards that isn't in the transaction.
  withdrawalMissing("withdrawal_missing"),
  votes("votes"),
  proposals("proposals"),
  mint("mint"),
  requiredSigners("required_signers"),
  treasuryDonation("treasury_donation"),
  currentTreasuryValue("current_treasury_value"),
  referenceInputs("reference_inputs"),
  scriptDataHash("script_data_hash"),

  /// Auxiliary data (metadata) or a hash committing to it.
  auxiliaryData("auxiliary_data"),

  /// A bundle has a different number of transactions than of intents. Its [TxViolation.txIndex] is the first
  /// transaction or intent without a counterpart.
  bundleSizeMismatch("bundle_size_mismatch");

  const TxViolationKind(this.wireName);

  final String wireName;
}

/// Checks a server-built transaction against what the flow asked for. Deny by default: anything the transaction does
/// that its [TxIntent] doesn't declare is a violation.
///
/// Pure and synchronous, no network access: run it before signing, for software and hardware wallets alike.
abstract final class TxVerifier {
  /// [currentSlot] is the slot now; one slot is one second on mainnet, preprod and preview, so [TxLimits.maxTtlAhead]
  /// counts in slots by its seconds.
  static TxVerdict verify({
    required CardanoTransaction tx,
    required TxIntent intent,
    required TxEffectsWallet wallet,
    required TxLimits limits,
    required BigInt currentSlot,
  }) => _verdictOf(
    _violationsOf(tx: tx, txIndex: 0, intent: intent, wallet: wallet, limits: limits, currentSlot: currentSlot),
  );

  /// Verifies the transactions of a multi-transaction flow, each against the intent at the same position.
  static TxVerdict verifyBundle({
    required List<CardanoTransaction> txs,
    required List<TxIntent> intents,
    required TxEffectsWallet wallet,
    required TxLimits limits,
    required BigInt currentSlot,
  }) {
    if (txs.length != intents.length) {
      return TxRefused(
        violations: [
          TxViolation(kind: TxViolationKind.bundleSizeMismatch, txIndex: min(txs.length, intents.length), index: null),
        ],
      );
    }
    return _verdictOf([
      for (final (txIndex, tx) in txs.indexed)
        ..._violationsOf(
          tx: tx,
          txIndex: txIndex,
          intent: intents[txIndex],
          wallet: wallet,
          limits: limits,
          currentSlot: currentSlot,
        ),
    ]);
  }

  static TxVerdict _verdictOf(List<TxViolation> violations) =>
      violations.isEmpty ? const TxVerified() : TxRefused(violations: violations);

  static List<TxViolation> _violationsOf({
    required CardanoTransaction tx,
    required int txIndex,
    required TxIntent intent,
    required TxEffectsWallet wallet,
    required TxLimits limits,
    required BigInt currentSlot,
  }) {
    final effects = TxEffects.of(tx);
    final violations = <TxViolation>[];
    void add(TxViolationKind kind, {int? index}) =>
        violations.add(TxViolation(kind: kind, txIndex: txIndex, index: index));

    // Outputs: each payment takes its own output, every other output must be the wallet's.
    final outputs = tx.body.outputs;
    // Which outputs could pay each payment. Whether one can depends on the output (its min-ADA comes from its own
    // encoding), so a greedy pick can take the only output another payment fits: assign by augmenting paths (Kuhn),
    // which pays every payment whenever some one-to-one assignment does, in any output order.
    final candidates = [
      for (final payment in intent.payments)
        [
          for (final (index, output) in outputs.indexed)
            if (_pays(effect: effects.outputs[index], output: output, payment: payment, limits: limits)) index,
        ],
    ];
    final paymentOfOutput = List<int?>.filled(outputs.length, null);
    bool assign(int paymentIndex, Set<int> visited) {
      for (final outputIndex in candidates[paymentIndex]) {
        if (!visited.add(outputIndex)) continue;
        final holder = paymentOfOutput[outputIndex];
        if (holder == null || assign(holder, visited)) {
          paymentOfOutput[outputIndex] = paymentIndex;
          return true;
        }
      }
      return false;
    }

    for (var paymentIndex = 0; paymentIndex < candidates.length; paymentIndex++) {
      if (!assign(paymentIndex, {})) {
        add(TxViolationKind.paymentNotPaid, index: paymentIndex);
      }
    }
    for (final (index, payment) in paymentOfOutput.indexed) {
      if (payment == null && !wallet.isOwnOutput(effects.outputs[index])) {
        add(TxViolationKind.outputNotOwn, index: index);
      }
    }
    for (final (index, output) in effects.outputs.indexed) {
      if (output.hasDatum || output.hasScriptRef) {
        add(TxViolationKind.outputDatumOrScriptRef, index: index);
      }
    }
    final collateralReturn = effects.collateralReturn;
    if (collateralReturn != null && !wallet.isOwnOutput(collateralReturn)) {
      add(TxViolationKind.collateralReturnNotOwn);
    }
    if (collateralReturn != null && (collateralReturn.hasDatum || collateralReturn.hasScriptRef)) {
      add(TxViolationKind.collateralReturnDatumOrScriptRef);
    }

    if (effects.fee > BigInt.from(limits.maxFeeLovelace)) {
      add(TxViolationKind.feeOverLimit);
    }
    final ttl = effects.ttl;
    if (ttl == null) {
      add(TxViolationKind.ttlMissing);
    } else if (ttl - currentSlot > BigInt.from(limits.maxTtlAhead.inSeconds)) {
      add(TxViolationKind.ttlTooFar);
    }
    final networkId = effects.networkId;
    if (networkId != null && networkId != wallet.receiveAddress.networkId) {
      add(TxViolationKind.wrongNetwork);
    }

    // Certificates: each own one is split into its parts, and each part must use up a declared certificate.
    final requiredLeft = List.generate(intent.certificates.length, (index) => index);
    final optionalLeft = List.of(intent.optionalCertificates);
    for (final (index, certificate) in effects.certificates.indexed) {
      if (!wallet.isOwnCertificate(certificate)) {
        add(TxViolationKind.certificateForeign, index: index);
        continue;
      }
      final parts = _declarablePartsOf(certificate);
      if (parts == null) {
        add(TxViolationKind.certificateNotDeclared, index: index);
        continue;
      }
      var allPartsDeclared = true;
      for (final part in parts) {
        final required = requiredLeft.firstWhereOrNull((declared) => _same(intent.certificates[declared], part));
        final optional = optionalLeft.firstWhereOrNull((declared) => _same(declared, part));
        if (required != null) {
          requiredLeft.remove(required);
        } else if (optional != null) {
          optionalLeft.remove(optional);
        } else {
          allPartsDeclared = false;
        }
      }
      if (!allPartsDeclared) {
        add(TxViolationKind.certificateNotDeclared, index: index);
      }
    }
    for (final declared in requiredLeft) {
      add(TxViolationKind.certificateMissing, index: declared);
    }

    // Withdrawals: only the wallet's own rewards, and only as declared.
    var ownRewardsWithdrawn = false;
    for (final (index, withdrawal) in effects.withdrawals.indexed) {
      if (!wallet.isOwnWithdrawal(withdrawal)) {
        add(TxViolationKind.withdrawalForeign, index: index);
        continue;
      }
      final declared = switch (intent.withdrawal) {
        TxIntentNoWithdrawal() => false,
        TxIntentAllOwnRewardsIfAny() => true,
        TxIntentOwnRewards(:final lovelace) => withdrawal.coin == lovelace,
      };
      if (declared) {
        ownRewardsWithdrawn = true;
      } else {
        add(TxViolationKind.withdrawalNotDeclared, index: index);
      }
    }
    final withdrawalRequired = switch (intent.withdrawal) {
      TxIntentNoWithdrawal() || TxIntentAllOwnRewardsIfAny() => false,
      TxIntentOwnRewards() => true,
    };
    if (withdrawalRequired && !ownRewardsWithdrawn) {
      add(TxViolationKind.withdrawalMissing);
    }

    // Nothing an app-built flow declares yet.
    if (effects.votes.isNotEmpty) add(TxViolationKind.votes);
    if (effects.proposals.isNotEmpty) add(TxViolationKind.proposals);
    if (effects.mint.isNotEmpty) add(TxViolationKind.mint);
    if (effects.requiredSigners.isNotEmpty) add(TxViolationKind.requiredSigners);
    if (effects.donation != null) add(TxViolationKind.treasuryDonation);
    if (effects.currentTreasuryValue != null) add(TxViolationKind.currentTreasuryValue);
    if (effects.referenceInputs.isNotEmpty) add(TxViolationKind.referenceInputs);
    if (effects.hasScriptDataHash) add(TxViolationKind.scriptDataHash);
    if (effects.hasAuxiliaryData || effects.hasAuxiliaryDataHash) add(TxViolationKind.auxiliaryData);

    return violations;
  }

  /// Whether [output] (with its [effect]) pays [payment]: its exact address and tokens, and its exact lovelace or,
  /// when that is below the output's min-ADA, from the min-ADA up to [TxLimits.paymentMinAdaSlackLovelace] more.
  static bool _pays({
    required TxOutputEffect effect,
    required CardanoTransactionOutput output,
    required TxIntentPayment payment,
    required TxLimits limits,
  }) {
    if (!const ListEquality<int>().equals(effect.address.value, payment.address.bytes) ||
        !_sameTokens(_tokensOf(effect.value), payment.tokens)) {
      return false;
    }
    final lovelace = effect.value.lovelace.toBigInt();
    // the ledger's min-ADA since Babbage: (160 + the serialized output's size) * coinsPerUTxOByte
    final minAda =
        BigInt.from(160 + cbor.encode(output.serialize(forJson: false)).length) * BigInt.from(limits.coinsPerUtxoByte);
    return payment.lovelace < minAda
        ? lovelace >= minAda && lovelace <= minAda + BigInt.from(TxLimits.paymentMinAdaSlackLovelace)
        : lovelace == payment.lovelace;
  }

  static Map<String, BigInt> _tokensOf(Value value) {
    final tokens = <String, BigInt>{};
    for (final multiAsset in value.multiAssets) {
      for (final asset in multiAsset.assets) {
        final unit = (multiAsset.policyId.hexValue + asset.assetName.hexValue).toLowerCase();
        tokens[unit] = (tokens[unit] ?? BigInt.zero) + asset.value.toBigInt();
      }
    }
    return tokens;
  }

  static bool _sameTokens(Map<String, BigInt> actual, Map<String, BigInt> declared) {
    final declaredByUnit = {
      for (final MapEntry(key: unit, value: quantity) in declared.entries) unit.toLowerCase(): quantity,
    };
    return {
      ...actual.keys,
      ...declaredByUnit.keys,
    }.every((unit) => (actual[unit] ?? BigInt.zero) == (declaredByUnit[unit] ?? BigInt.zero));
  }

  /// The declarable certificates [certificate] amounts to, or null for a kind no intent can declare.
  static List<TxIntentCertificate>? _declarablePartsOf(Certificate certificate) => switch (certificate) {
    Certificate_StakeRegistrationLegacy() || Certificate_StakeRegistration() => const [TxIntentStakeRegistration()],
    Certificate_StakeDeRegistrationLegacy() ||
    Certificate_StakeDeRegistration() => const [TxIntentStakeDeregistration()],
    Certificate_StakeDelegation(:final stakePoolId) => [TxIntentPoolDelegation(pool: stakePoolId)],
    Certificate_VoteDelegation(:final dRep) => [TxIntentVoteDelegation(dRep: dRep)],
    Certificate_StakeVoteDelegation(:final stakePoolId, :final dRep) => [
      TxIntentPoolDelegation(pool: stakePoolId),
      TxIntentVoteDelegation(dRep: dRep),
    ],
    Certificate_StakeRegistrationDelegation(:final stakePoolId) => [
      const TxIntentStakeRegistration(),
      TxIntentPoolDelegation(pool: stakePoolId),
    ],
    Certificate_VoteRegistrationDelegation(:final dRep) => [
      const TxIntentStakeRegistration(),
      TxIntentVoteDelegation(dRep: dRep),
    ],
    Certificate_StakeVoteRegistrationDelegation(:final stakePoolId, :final dRep) => [
      const TxIntentStakeRegistration(),
      TxIntentPoolDelegation(pool: stakePoolId),
      TxIntentVoteDelegation(dRep: dRep),
    ],
    Certificate_PoolRegistration() ||
    Certificate_PoolRetirement() ||
    Certificate_AuthorizeCommitteeHot() ||
    Certificate_ResignCommitteeCold() ||
    Certificate_RegisterDRep() ||
    Certificate_UnregisterDRep() ||
    Certificate_UpdateDRep() => null,
  };

  static bool _same(TxIntentCertificate declared, TxIntentCertificate part) => switch (declared) {
    TxIntentStakeRegistration() => part is TxIntentStakeRegistration,
    TxIntentStakeDeregistration() => part is TxIntentStakeDeregistration,
    TxIntentPoolDelegation(:final pool) =>
      part is TxIntentPoolDelegation && const ListEquality<int>().equals(pool.poolKeyHash, part.pool.poolKeyHash),
    TxIntentVoteDelegation(:final dRep) => part is TxIntentVoteDelegation && _sameDRep(dRep, part.dRep),
  };

  static bool _sameDRep(Drep declared, Drep actual) => switch (declared) {
    Drep_AddrKeyHash(:final hash) => actual is Drep_AddrKeyHash && hash.toLowerCase() == actual.hash.toLowerCase(),
    Drep_ScriptHash(:final hash) => actual is Drep_ScriptHash && hash.toLowerCase() == actual.hash.toLowerCase(),
    Drep_Abstain() => actual is Drep_Abstain,
    Drep_NoConfidence() => actual is Drep_NoConfidence,
  };
}
