import "dart:typed_data";

import "package:cardano_dart_types/cardano_dart_types.dart";
import "package:cardano_flutter_sdk/cardano_flutter_sdk.dart";
import "package:collection/collection.dart";
import "package:test/test.dart";

// Made-up credentials: a testnet base address (payment 0x11.., stake 0x22..) as the wallet's receive address, an
// enterprise address (0x33..) as the recipient, and another (0xab..) as a stranger.
Uint8List filled(int length, int byte) => Uint8List.fromList(List.filled(length, byte));

final receiveAddress = CardanoAddress([0x00, ...filled(28, 0x11), ...filled(28, 0x22)]);
final recipient = CardanoAddress([0x60, ...filled(28, 0x33)]);
final stranger = Address(value: [0x60, ...filled(28, 0xab)]);
final wallet = TxEffectsWallet(
  receiveAddress: receiveAddress,
  dRepKeyHash: Uint8List(28),
  committeeColdKeyHash: Uint8List(28),
  committeeHotKeyHash: Uint8List(28),
);
final ownStakeCredential = Credential(CredType.ADDR_KEY_HASH, receiveAddress.stakeCredentialsBytes ?? Uint8List(0));
final foreignStakeCredential = Credential(CredType.ADDR_KEY_HASH, filled(28, 0xcd));
final ownRewardAddress = wallet.rewardAddressBech32 ?? "";
final foreignRewardAddress = [0xe0, ...List.filled(28, 0xcd)].addressBech32Encode();

/// A made-up token with a 5-byte asset name.
const tokenUnit = "${"55555555555555555555555555555555555555555555555555555555"}0102030405";
final pool = StakePoolId(filled(28, 0x77));
final otherPool = StakePoolId(filled(28, 0x88));
final dRepKey = Drep.addrKeyHash(hash: "aa" * 28);

const sixHours = Duration(hours: 6);
const limits = TxLimits(maxTtlAhead: sixHours);

const controlFee = 170000;
const controlChange = 100000000;

CborList inputsCbor(int count) => CborList([
  for (var index = 0; index < count; index++) CborList([CborBytes(filled(32, 0x44)), CborSmallInt(index)]),
]);

CborMap outputCbor(List<int> address, int lovelace) =>
    CborMap({const CborSmallInt(0): CborBytes(address), const CborSmallInt(1): CborSmallInt(lovelace)});

/// A 2 ADA send: one made-up input, 2 ADA to [recipient], the change to [receiveAddress], a TTL.
final control = CardanoTransaction.deserializeBytes(
  Uint8List.fromList(
    cbor.encode(
      CborList([
        CborMap({
          const CborSmallInt(0): inputsCbor(1),
          const CborSmallInt(1): CborList([
            outputCbor(recipient.bytes, 2000000),
            outputCbor(receiveAddress.bytes, controlChange),
          ]),
          const CborSmallInt(2): const CborSmallInt(controlFee),
          const CborSmallInt(3): const CborSmallInt(150000000),
        }),
        CborMap({}),
        const CborBool(true),
        const CborNull(),
      ]),
    ),
  ),
);

TxIntentPayment ada(BigInt lovelace) => TxIntentPayment(address: recipient, lovelace: lovelace, tokens: const {});

final twoAda = ada(BigInt.from(2000000));

TxIntent intent({
  List<TxIntentPayment>? payments,
  List<TxIntentCertificate> certificates = const [],
  List<TxIntentCertificate> optionalCertificates = const [],
  TxIntentWithdrawal withdrawal = const TxIntentNoWithdrawal(),
}) => TxIntent(
  payments: payments ?? [twoAda],
  certificates: certificates,
  optionalCertificates: optionalCertificates,
  withdrawal: withdrawal,
);

/// The slot 2 h before [tx]'s TTL.
BigInt slotOf(CardanoTransaction tx) => (tx.body.ttl?.toBigInt() ?? BigInt.zero) - BigInt.from(7200);

TxVerdict verify(
  CardanoTransaction tx,
  TxIntent intent, {
  TxLimits limits = limits,
  BigInt? currentSlot,
}) => TxVerifier.verify(
  tx: tx,
  intent: intent,
  wallet: wallet,
  limits: limits,
  currentSlot: currentSlot ?? slotOf(control),
);

TxViolation v(TxViolationKind kind, {int? index, int txIndex = 0}) =>
    TxViolation(kind: kind, txIndex: txIndex, index: index);

List<TxViolation> violationsOf(TxVerdict verdict) => switch (verdict) {
  TxVerified() => const [],
  TxRefused(:final violations) => violations,
};

void expectVerified(TxVerdict verdict) => expect(violationsOf(verdict), isEmpty);

void expectRefused(TxVerdict verdict, List<TxViolation> expected) {
  expect(verdict, isA<TxRefused>());
  expect(violationsOf(verdict), unorderedEquals(expected));
}

CardanoTransaction withBody(CardanoTransactionBody Function(CardanoTransactionBody body) edit) =>
    control.copyWith(body: edit(control.body));

/// [control] with body map key [key] set to [value], through CBOR, for fields without a convenient Dart constructor.
CardanoTransaction withBodyKey(int key, CborValue value) {
  final txList = cbor.decode(control.serializeAsBytes());
  if (txList is! CborList) throw StateError("not a list");
  final body = txList.first;
  if (body is! CborMap) throw StateError("not a map");
  final edited = CborList([
    CborMap({...body, CborSmallInt(key): value}),
    ...txList.skip(1),
  ]);
  return CardanoTransaction.deserializeBytes(Uint8List.fromList(cbor.encode(edited)));
}

/// A pre-Babbage array output (79 bytes for 1000 of [tokenUnit] to [recipient]).
CardanoTransactionOutput legacyOutput(Address address, Value value) => CardanoTransactionOutput.legacy(
  address: address,
  value: value,
  outDatumHash: null,
  lengthType: CborLengthType.definite,
);

CardanoTransactionOutput output(Address address, Value value) => CardanoTransactionOutput.postAlonzo(
  address: address,
  value: value,
  outDatum: null,
  scriptRef: null,
  lengthType: CborLengthType.definite,
);

Address addressOf(CardanoAddress address) => Address(value: address.bytes);

Value lovelace(int lovelace) => Value.v0(lovelace: CborInt(BigInt.from(lovelace)));

Value tokens(int lovelace, int quantity) => Value.v1(
  lovelace: CborInt(BigInt.from(lovelace)),
  mA: [
    MultiAsset(
      policyId: PolicyId.fromHex(tokenUnit.substring(0, 56)),
      assets: [Asset(assetName: AssetName.fromHex(tokenUnit.substring(56)), value: CborInt(BigInt.from(quantity)))],
    ),
  ],
);

CardanoTransaction withOutputs(List<CardanoTransactionOutput> outputs) =>
    withBody((body) => body.copyWith(outputs: outputs));

CardanoTransaction withCertificates(List<Certificate> certificates) => withBody(
  (body) => body.copyWith(
    certs: Certificates(certificates: certificates, cborTags: const [], lengthType: CborLengthType.definite),
  ),
);

CardanoTransaction withWithdrawals(List<Withdraw> withdrawals) =>
    withBody((body) => body.copyWith(withdrawals: withdrawals));

Certificate poolDelegation(Credential credential, StakePoolId pool) =>
    Certificate.stakeDelegation(stakeCredential: credential, stakePoolId: pool);

Certificate voteDelegation(Drep dRep) => Certificate.voteDelegation(stakeCredential: ownStakeCredential, dRep: dRep);

final deposit = CborInt(BigInt.from(2000000));

void main() {
  group("altered 2 ADA sends", () {
    final payment = control.body.outputs.first;
    final change = control.body.outputs.last;
    final ttl = control.body.ttl?.toBigInt() ?? BigInt.zero;

    test("the unaltered send passes", () => expectVerified(verify(control, intent())));

    final cases = <String, (CardanoTransaction, List<TxViolation>)>{
      "a tx paying the amount to another address": (
        withOutputs([output(stranger, lovelace(2000000)), change]),
        [v(TxViolationKind.paymentNotPaid, index: 0), v(TxViolationKind.outputNotOwn, index: 0)],
      ),
      "a tx paying the recipient 1 ADA more": (
        withOutputs([
          output(addressOf(recipient), lovelace(3000000)),
          output(addressOf(receiveAddress), lovelace(controlChange - 1000000)),
        ]),
        [v(TxViolationKind.paymentNotPaid, index: 0), v(TxViolationKind.outputNotOwn, index: 0)],
      ),
      "a tx paying the recipient an extra token": (
        withOutputs([output(addressOf(recipient), tokens(2000000, 1)), change]),
        [v(TxViolationKind.paymentNotPaid, index: 0), v(TxViolationKind.outputNotOwn, index: 0)],
      ),
      "a tx with the fee raised by 2 ADA": (
        withBody(
          (body) => body.copyWith(
            fee: CborInt(BigInt.from(controlFee + 2000000)),
            outputs: [payment, output(addressOf(receiveAddress), lovelace(controlChange - 2000000))],
          ),
        ),
        [v(TxViolationKind.feeOverLimit)],
      ),
      "a tx with the change dropped": (
        withBody((body) => body.copyWith(fee: CborInt(BigInt.from(controlFee + controlChange)), outputs: [payment])),
        [v(TxViolationKind.feeOverLimit)],
      ),
      "a tx with the change to a stranger": (
        withOutputs([payment, output(stranger, lovelace(controlChange))]),
        [v(TxViolationKind.outputNotOwn, index: 1)],
      ),
      "a tx with an extra output to a stranger": (
        withOutputs([payment, change, output(stranger, lovelace(2000000))]),
        [v(TxViolationKind.outputNotOwn, index: 2)],
      ),
      "a tx with a collateral return to a stranger": (
        withBody((body) => body.copyWith(collateralReturn: output(stranger, lovelace(5000000)))),
        [v(TxViolationKind.collateralReturnNotOwn)],
      ),
      "a tx with a treasury donation": (
        withBody((body) => body.copyWith(donation: CborInt(BigInt.from(2000000)))),
        [v(TxViolationKind.treasuryDonation)],
      ),
      "a tx deregistering the wallet's stake key": (
        withCertificates([Certificate.stakeDeRegistration(stakeCredential: ownStakeCredential, coin: deposit)]),
        [v(TxViolationKind.certificateNotDeclared, index: 0)],
      ),
      "a tx delegating the wallet's stake to a pool": (
        withCertificates([poolDelegation(ownStakeCredential, otherPool)]),
        [v(TxViolationKind.certificateNotDeclared, index: 0)],
      ),
      "a tx delegating the wallet's vote to a DRep": (
        withCertificates([voteDelegation(dRepKey)]),
        [v(TxViolationKind.certificateNotDeclared, index: 0)],
      ),
      "a tx withdrawing someone else's rewards": (
        withWithdrawals([Withdraw(foreignRewardAddress, BigInt.from(10000000))]),
        [v(TxViolationKind.withdrawalForeign, index: 0)],
      ),
      "a tx requiring another key's signature": (
        withBody(
          (body) => body.copyWith(
            requiredSigners: RequiredSigners(signersBytes: [filled(28, 0xcd)], cborTags: const []),
          ),
        ),
        [v(TxViolationKind.requiredSigners)],
      ),
      "a tx committing to auxiliary data": (
        withBody((body) => body.copyWith(metadataHash: filled(32, 0xee))),
        [v(TxViolationKind.auxiliaryData)],
      ),
      "a tx with a TTL ten years out": (
        withBody((body) => body.copyWith(ttl: CborInt(ttl + BigInt.from(10 * 365 * 24 * 3600)))),
        [v(TxViolationKind.ttlTooFar)],
      ),
      "a tx with a reference input": (withBodyKey(18, inputsCbor(1)), [v(TxViolationKind.referenceInputs)]),
      "a tx with a script data hash": (
        withBody((body) => body.copyWith(scriptDataHash: filled(32, 0xee))),
        [v(TxViolationKind.scriptDataHash)],
      ),
      "a tx for mainnet": (
        withBody((body) => body.copyWith(networkId: NetworkId.mainnet)),
        [v(TxViolationKind.wrongNetwork)],
      ),
      // more of the wallet's own coins, all back as change: no loss
      "a tx spending more of the wallet's inputs": (withBodyKey(0, inputsCbor(3)), []),
    };

    for (final MapEntry(key: name, value: (tx, expected)) in cases.entries) {
      test("$name ${expected.isEmpty ? "passes" : "is refused"}", () {
        if (expected.isEmpty) {
          expectVerified(verify(tx, intent()));
        } else {
          expectRefused(verify(tx, intent()), expected);
        }
      });
    }
  });

  group("payments", () {
    test("each payment needs its own output: two equal payments need two outputs", () {
      expectRefused(verify(control, intent(payments: [twoAda, twoAda])), [
        v(TxViolationKind.paymentNotPaid, index: 1),
      ]);
      final twoOutputs = withOutputs([control.body.outputs.first, ...control.body.outputs]);
      expectVerified(verify(twoOutputs, intent(payments: [twoAda, twoAda])));
    });

    test("the exact lovelace is paid when the request is at or above min-ADA", () {
      expectVerified(verify(control, intent(payments: [ada(BigInt.from(2000000))])));
      expectRefused(verify(control, intent(payments: [ada(BigInt.from(1999999))])), [
        v(TxViolationKind.paymentNotPaid, index: 0),
        v(TxViolationKind.outputNotOwn, index: 0),
      ]);
    });

    test("a request below min-ADA is paid with min-ADA up to 5 ADA more", () {
      // 1000 of a token to an enterprise address as an array output: min-ADA (160 + 79 bytes) * 4310 = 1030090
      const minAda = 1030090;
      final payment = TxIntentPayment(
        address: recipient,
        lovelace: BigInt.from(1000000),
        tokens: {tokenUnit: BigInt.from(1000)},
      );
      for (final (paid, passes) in [
        (minAda, true),
        (minAda + TxLimits.paymentMinAdaSlackLovelace, true),
        (minAda - 1, false),
        (minAda + TxLimits.paymentMinAdaSlackLovelace + 1, false),
      ]) {
        final tx = withOutputs([legacyOutput(addressOf(recipient), tokens(paid, 1000)), control.body.outputs.last]);
        final verdict = verify(tx, intent(payments: [payment]));
        if (passes) {
          expectVerified(verdict);
        } else {
          expectRefused(verdict, [
            v(TxViolationKind.paymentNotPaid, index: 0),
            v(TxViolationKind.outputNotOwn, index: 0),
          ]);
        }
      }
      // min-ADA comes from the output's own bytes: the same output as a map is 2 bytes longer, min-ADA 1038710
      final mapOutput = withOutputs([output(addressOf(recipient), tokens(minAda, 1000)), control.body.outputs.last]);
      expectRefused(verify(mapOutput, intent(payments: [payment])), [
        v(TxViolationKind.paymentNotPaid, index: 0),
        v(TxViolationKind.outputNotOwn, index: 0),
      ]);
      final mapMinAda = withOutputs([output(addressOf(recipient), tokens(1038710, 1000)), control.body.outputs.last]);
      expectVerified(verify(mapMinAda, intent(payments: [payment])));
    });

    test("a below-min-ADA payment doesn't take the output of an exact payment to the same address and tokens", () {
      TxIntentPayment paying(int lovelace) => TxIntentPayment(
        address: recipient,
        lovelace: BigInt.from(lovelace),
        tokens: {tokenUnit: BigInt.from(1000)},
      );
      final tx = withOutputs([
        legacyOutput(addressOf(recipient), tokens(2000000, 1000)),
        legacyOutput(addressOf(recipient), tokens(1030090, 1000)),
        control.body.outputs.last,
      ]);
      expectVerified(verify(tx, intent(payments: [paying(1000000), paying(2000000)])));
    });

    test("matching doesn't depend on output order when outputs differ in encoding (min-ADA)", () {
      TxIntentPayment paying(int lovelace) => TxIntentPayment(
        address: recipient,
        lovelace: BigInt.from(lovelace),
        tokens: {tokenUnit: BigInt.from(1000)},
      );
      // 1,035,000 is below the map output's min-ADA (1,038,710) but not the legacy output's (1,030,090), so only the
      // map output pays it; 1,000,000 is below both, so the legacy output must be left for it
      final mapOutput = output(addressOf(recipient), tokens(2000000, 1000));
      final legacy = legacyOutput(addressOf(recipient), tokens(1030090, 1000));
      final payments = intent(payments: [paying(1000000), paying(1035000)]);
      expectVerified(verify(withOutputs([mapOutput, legacy, control.body.outputs.last]), payments));
      expectVerified(verify(withOutputs([legacy, mapOutput, control.body.outputs.last]), payments));
    });

    test("the exact tokens are paid, and the unit is matched case-insensitively", () {
      final tx = withOutputs([legacyOutput(addressOf(recipient), tokens(1030090, 1000)), control.body.outputs.last]);
      TxIntentPayment paying(Map<String, BigInt> tokens) =>
          TxIntentPayment(address: recipient, lovelace: BigInt.zero, tokens: tokens);

      expectVerified(
        verify(
          tx,
          intent(
            payments: [
              paying({tokenUnit.toUpperCase(): BigInt.from(1000)}),
            ],
          ),
        ),
      );
      for (final wrong in [
        <String, BigInt>{tokenUnit: BigInt.from(999)},
        <String, BigInt>{},
        {tokenUnit: BigInt.from(1000), "${"00" * 28}01": BigInt.one},
      ]) {
        expectRefused(verify(tx, intent(payments: [paying(wrong)])), [
          v(TxViolationKind.paymentNotPaid, index: 0),
          v(TxViolationKind.outputNotOwn, index: 0),
        ]);
      }
    });

    test("every output that pays nothing goes to the receive address", () {
      expectVerified(verify(control, intent()));
      final strangerChange = withOutputs([control.body.outputs.first, output(stranger, lovelace(5000000))]);
      expectRefused(verify(strangerChange, intent()), [v(TxViolationKind.outputNotOwn, index: 1)]);
      // the wallet's other addresses aren't its change: the receive address with another stake part
      final otherOwnAddress = Address(value: [...receiveAddress.bytes.take(29), ...List.filled(28, 0xcd)]);
      final otherAddressChange = withOutputs([control.body.outputs.first, output(otherOwnAddress, lovelace(5000000))]);
      expectRefused(verify(otherAddressChange, intent()), [v(TxViolationKind.outputNotOwn, index: 1)]);
    });

    test("no output may carry a datum or a reference script", () {
      final withDatum = withOutputs([
        control.body.outputs.first,
        CardanoTransactionOutput.postAlonzo(
          address: addressOf(receiveAddress),
          value: lovelace(5000000),
          outDatum: null,
          scriptRef: Uint8List.fromList([0x82, 0x00, 0x41, 0x00]),
          lengthType: CborLengthType.definite,
        ),
      ]);
      expectRefused(verify(withDatum, intent()), [v(TxViolationKind.outputDatumOrScriptRef, index: 1)]);
    });

    test("a collateral return goes to the receive address", () {
      expectVerified(
        verify(withBody((body) => body.copyWith(collateralReturn: control.body.outputs.last)), intent()),
      );
      expectRefused(
        verify(withBody((body) => body.copyWith(collateralReturn: output(stranger, lovelace(5000000)))), intent()),
        [v(TxViolationKind.collateralReturnNotOwn)],
      );
    });

    test("a collateral return carries no datum and no reference script", () {
      CardanoTransaction withCollateralReturn({required OutputDatum? datum, required Uint8List? scriptRef}) => withBody(
        (body) => body.copyWith(
          collateralReturn: CardanoTransactionOutput.postAlonzo(
            address: addressOf(receiveAddress),
            value: lovelace(5000000),
            outDatum: datum,
            scriptRef: scriptRef,
            lengthType: CborLengthType.definite,
          ),
        ),
      );
      expectRefused(
        verify(withCollateralReturn(datum: OutputDatum.hash(filled(32, 0xee)), scriptRef: null), intent()),
        [
          v(TxViolationKind.collateralReturnDatumOrScriptRef),
        ],
      );
      expectRefused(
        verify(withCollateralReturn(datum: null, scriptRef: Uint8List.fromList([0x82, 0x00, 0x41, 0x00])), intent()),
        [
          v(TxViolationKind.collateralReturnDatumOrScriptRef),
        ],
      );
    });
  });

  group("fee", () {
    CardanoTransaction withFee(int fee) => withBody((body) => body.copyWith(fee: CborInt(BigInt.from(fee))));

    test("at most 2 ADA by default", () {
      expectVerified(verify(withFee(TxLimits.appBuiltMaxFeeLovelace), intent()));
      expectRefused(verify(withFee(TxLimits.appBuiltMaxFeeLovelace + 1), intent()), [
        v(TxViolationKind.feeOverLimit),
      ]);
    });

    test("a flow may pass a lower limit", () {
      const lower = TxLimits(maxTtlAhead: sixHours, maxFeeLovelace: 500000);
      expectVerified(verify(withFee(500000), intent(), limits: lower));
      expectRefused(verify(withFee(500001), intent(), limits: lower), [v(TxViolationKind.feeOverLimit)]);
    });
  });

  group("TTL", () {
    final ttl = control.body.ttl?.toBigInt() ?? BigInt.zero;

    test("is required", () {
      expectRefused(verify(withBody((body) => body.copyWith(ttl: null)), intent()), [v(TxViolationKind.ttlMissing)]);
    });

    test("is at most maxTtlAhead past the current slot", () {
      final sixHoursBefore = ttl - BigInt.from(sixHours.inSeconds);
      expectVerified(verify(control, intent(), currentSlot: sixHoursBefore));
      expectRefused(verify(control, intent(), currentSlot: sixHoursBefore - BigInt.one), [
        v(TxViolationKind.ttlTooFar),
      ]);
      const oneHour = TxLimits(maxTtlAhead: Duration(hours: 1));
      expectRefused(verify(control, intent(), limits: oneHour, currentSlot: ttl - BigInt.from(7200)), [
        v(TxViolationKind.ttlTooFar),
      ]);
    });
  });

  test("a network id other than the receive address's is refused, the same one passes", () {
    expectVerified(verify(withBody((body) => body.copyWith(networkId: NetworkId.testnet)), intent()));
    expectRefused(verify(withBody((body) => body.copyWith(networkId: NetworkId.mainnet)), intent()), [
      v(TxViolationKind.wrongNetwork),
    ]);
  });

  group("certificates", () {
    final abstain = TxIntentVoteDelegation(dRep: Drep.abstain());

    test("none are allowed unless declared", () {
      expectRefused(verify(withCertificates([voteDelegation(Drep.abstain())]), intent()), [
        v(TxViolationKind.certificateNotDeclared, index: 0),
      ]);
    });

    test("an optional Always Abstain vote delegation may be there or not, at most once", () {
      final optional = intent(optionalCertificates: [abstain]);
      expectVerified(verify(control, optional));
      expectVerified(verify(withCertificates([voteDelegation(Drep.abstain())]), optional));
      expectRefused(
        verify(withCertificates([voteDelegation(Drep.abstain()), voteDelegation(Drep.abstain())]), optional),
        [
          v(TxViolationKind.certificateNotDeclared, index: 1),
        ],
      );
      // declared Abstain doesn't allow another DRep
      for (final dRep in [dRepKey, Drep.noConfidence(), Drep.scriptHash(hash: "aa" * 28)]) {
        expectRefused(verify(withCertificates([voteDelegation(dRep)]), optional), [
          v(TxViolationKind.certificateNotDeclared, index: 0),
        ]);
      }
    });

    test("a vote delegation to a given DRep", () {
      final toDRep = intent(
        certificates: [TxIntentVoteDelegation(dRep: Drep.addrKeyHash(hash: "AA" * 28))],
      );
      expectVerified(verify(withCertificates([voteDelegation(dRepKey)]), toDRep));
      expectRefused(verify(withCertificates([voteDelegation(Drep.addrKeyHash(hash: "bb" * 28))]), toDRep), [
        v(TxViolationKind.certificateNotDeclared, index: 0),
        v(TxViolationKind.certificateMissing, index: 0),
      ]);
    });

    test("a required pool delegation must be there, to the declared pool", () {
      final delegation = intent(
        certificates: [TxIntentPoolDelegation(pool: pool)],
        optionalCertificates: [const TxIntentStakeRegistration(), abstain],
      );
      expectVerified(verify(withCertificates([poolDelegation(ownStakeCredential, pool)]), delegation));
      expectVerified(
        verify(
          withCertificates([
            Certificate.stakeRegistration(stakeCredential: ownStakeCredential, coin: deposit),
            poolDelegation(ownStakeCredential, pool),
            voteDelegation(Drep.abstain()),
          ]),
          delegation,
        ),
      );
      expectRefused(verify(control, delegation), [v(TxViolationKind.certificateMissing, index: 0)]);
      expectRefused(verify(withCertificates([poolDelegation(ownStakeCredential, otherPool)]), delegation), [
        v(TxViolationKind.certificateNotDeclared, index: 0),
        v(TxViolationKind.certificateMissing, index: 0),
      ]);
    });

    test("a combined certificate needs each of its parts declared", () {
      final combined = withCertificates([
        Certificate.stakeVoteRegistrationDelegation(
          stakeCredential: ownStakeCredential,
          stakePoolId: pool,
          dRep: Drep.abstain(),
          coin: deposit,
        ),
      ]);
      expectVerified(
        verify(
          combined,
          intent(
            certificates: [
              const TxIntentStakeRegistration(),
              TxIntentPoolDelegation(pool: pool),
              abstain,
            ],
          ),
        ),
      );
      expectRefused(
        verify(
          combined,
          intent(
            certificates: [
              TxIntentPoolDelegation(pool: pool),
              abstain,
            ],
          ),
        ),
        [
          v(TxViolationKind.certificateNotDeclared, index: 0),
        ],
      );
    });

    test("stake registration and deregistration, pre-Conway and Conway", () {
      final register = intent(certificates: [const TxIntentStakeRegistration()]);
      final deregister = intent(certificates: [const TxIntentStakeDeregistration()]);
      expectVerified(
        verify(withCertificates([Certificate.stakeRegistrationLegacy(stakeCredential: ownStakeCredential)]), register),
      );
      expectVerified(
        verify(
          withCertificates([Certificate.stakeDeRegistration(stakeCredential: ownStakeCredential, coin: deposit)]),
          deregister,
        ),
      );
      expectRefused(
        verify(
          withCertificates([Certificate.stakeDeRegistrationLegacy(stakeCredential: ownStakeCredential)]),
          register,
        ),
        [v(TxViolationKind.certificateNotDeclared, index: 0), v(TxViolationKind.certificateMissing, index: 0)],
      );
    });

    test("one for someone else's credential is refused even when its kind is declared", () {
      final delegation = intent(optionalCertificates: [TxIntentPoolDelegation(pool: pool)]);
      expectRefused(verify(withCertificates([poolDelegation(foreignStakeCredential, pool)]), delegation), [
        v(TxViolationKind.certificateForeign, index: 0),
      ]);
      // a script credential with the wallet's key hash is someone else's
      final scriptCredential = Credential(CredType.SCRIPT_HASH, ownStakeCredential.vKeyHash);
      expectRefused(verify(withCertificates([poolDelegation(scriptCredential, pool)]), delegation), [
        v(TxViolationKind.certificateForeign, index: 0),
      ]);
    });

    test("DRep, committee and pool certificates can't be declared", () {
      expectRefused(
        verify(
          withCertificates([
            Certificate.registerDRep(dRepCredential: wallet.dRepCredential, coin: deposit, anchor: null),
            Certificate.resignCommitteeCold(committeeColdCredential: wallet.committeeColdCredential, anchor: null),
            Certificate.poolRetirement(operator: pool, epoch: CborInt(BigInt.from(100))),
          ]),
          intent(),
        ),
        [
          v(TxViolationKind.certificateNotDeclared, index: 0),
          v(TxViolationKind.certificateNotDeclared, index: 1),
          v(TxViolationKind.certificateForeign, index: 2),
        ],
      );
    });
  });

  group("withdrawals", () {
    final ownTen = Withdraw(ownRewardAddress, BigInt.from(10000000));

    test("none are allowed unless declared", () {
      expectRefused(verify(withWithdrawals([ownTen]), intent()), [
        v(TxViolationKind.withdrawalNotDeclared, index: 0),
      ]);
    });

    test("all own rewards, if any", () {
      final allIfAny = intent(withdrawal: const TxIntentAllOwnRewardsIfAny());
      expectVerified(verify(withWithdrawals([ownTen]), allIfAny));
      expectVerified(verify(control, allIfAny));
    });

    test("an exact amount of own rewards must be withdrawn", () {
      final exact = intent(withdrawal: TxIntentOwnRewards(lovelace: BigInt.from(10000000)));
      expectVerified(verify(withWithdrawals([ownTen]), exact));
      expectRefused(verify(control, exact), [v(TxViolationKind.withdrawalMissing)]);
      expectRefused(verify(withWithdrawals([Withdraw(ownRewardAddress, BigInt.from(10000001))]), exact), [
        v(TxViolationKind.withdrawalNotDeclared, index: 0),
        v(TxViolationKind.withdrawalMissing),
      ]);
    });

    test("one from someone else's reward account is always refused", () {
      expectRefused(
        verify(
          withWithdrawals([ownTen, Withdraw(foreignRewardAddress, BigInt.from(10000000))]),
          intent(withdrawal: const TxIntentAllOwnRewardsIfAny()),
        ),
        [v(TxViolationKind.withdrawalForeign, index: 1)],
      );
    });
  });

  group("refused outright", () {
    final hash32 = CborBytes(List.filled(32, 0xee));
    final cases = <String, (CardanoTransaction, TxViolationKind)>{
      "votes": (
        withBodyKey(
          19,
          CborMap({
            CborList([const CborSmallInt(2), CborBytes(List.filled(28, 0xdd))]): CborMap({
              CborList([hash32, const CborSmallInt(0)]): CborList([const CborSmallInt(1), const CborNull()]),
            }),
          }),
        ),
        TxViolationKind.votes,
      ),
      "proposals": (
        withBodyKey(
          20,
          CborList([
            CborList([
              CborInt(BigInt.from(100000000000)),
              CborBytes(ownRewardAddress.bech32Decode()),
              CborList([const CborSmallInt(6)]),
              CborList([CborString("https://example.com"), hash32]),
            ]),
          ]),
        ),
        TxViolationKind.proposals,
      ),
      "current treasury value": (withBodyKey(21, CborInt(BigInt.from(1000))), TxViolationKind.currentTreasuryValue),
      "mint": (
        withBody(
          (body) => body.copyWith(
            mint: [
              MultiAsset(
                policyId: PolicyId.fromHex("ab" * 28),
                assets: [Asset(assetName: AssetName.fromHex("01"), value: CborInt(BigInt.one))],
              ),
            ],
          ),
        ),
        TxViolationKind.mint,
      ),
    };
    for (final MapEntry(key: name, value: (tx, kind)) in cases.entries) {
      test(name, () => expectRefused(verify(tx, intent()), [v(kind)]));
    }
  });

  group("verifyBundle", () {
    final unstakeTx = withBody(
      (body) => body.copyWith(
        outputs: [body.outputs.last],
        certs: Certificates(
          certificates: [Certificate.stakeDeRegistration(stakeCredential: ownStakeCredential, coin: deposit)],
          cborTags: const [],
          lengthType: CborLengthType.definite,
        ),
        withdrawals: [Withdraw(ownRewardAddress, BigInt.from(10000000))],
      ),
    );
    final abstainTx = withCertificates([voteDelegation(Drep.abstain())]).copyWith(
      body: withCertificates([voteDelegation(Drep.abstain())]).body.copyWith(outputs: [control.body.outputs.last]),
    );
    final intents = [
      intent(
        payments: [],
        certificates: [TxIntentVoteDelegation(dRep: Drep.abstain())],
      ),
      intent(
        payments: [],
        certificates: [const TxIntentStakeDeregistration()],
        withdrawal: TxIntentOwnRewards(lovelace: BigInt.from(10000000)),
      ),
    ];
    TxVerdict bundle(List<CardanoTransaction> txs) => TxVerifier.verifyBundle(
      txs: txs,
      intents: intents,
      wallet: wallet,
      limits: limits,
      currentSlot: slotOf(control),
    );

    test("each transaction is verified against the intent at its position", () {
      expectVerified(bundle([abstainTx, unstakeTx]));
      expectRefused(bundle([unstakeTx, abstainTx]), [
        v(TxViolationKind.certificateNotDeclared, index: 0),
        v(TxViolationKind.certificateMissing, index: 0),
        v(TxViolationKind.withdrawalNotDeclared, index: 0),
        v(TxViolationKind.certificateNotDeclared, index: 0, txIndex: 1),
        v(TxViolationKind.certificateMissing, index: 0, txIndex: 1),
        v(TxViolationKind.withdrawalMissing, txIndex: 1),
      ]);
    });

    test("a different number of transactions than intents is refused", () {
      expectRefused(bundle([abstainTx]), [v(TxViolationKind.bundleSizeMismatch, txIndex: 1)]);
      expectRefused(bundle([abstainTx, unstakeTx, unstakeTx]), [v(TxViolationKind.bundleSizeMismatch, txIndex: 2)]);
    });
  });

  test("TxViolationKind wire names are unique snake_case", () {
    final names = TxViolationKind.values.map((kind) => kind.wireName).toList();
    expect(names.toSet(), hasLength(names.length));
    expect(names.whereNot((name) => RegExp(r"^[a-z]+(_[a-z]+)*$").hasMatch(name)), isEmpty);
  });
}
