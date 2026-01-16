;; title: TaxDAO
;; version: 1.0.0
;; summary: Citizen voting protocol for property assessment challenges
;; description: Decentralized tax dispute resolution and fairness-based valuation review oracles

;; ============================================
;; TRAITS
;; ============================================

;; ============================================
;; CONSTANTS
;; ============================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-CHALLENGE-NOT-FOUND (err u101))
(define-constant ERR-CHALLENGE-ALREADY-EXISTS (err u102))
(define-constant ERR-VOTING-CLOSED (err u103))
(define-constant ERR-VOTING-OPEN (err u104))
(define-constant ERR-ALREADY-VOTED (err u105))
(define-constant ERR-INSUFFICIENT-STAKE (err u106))
(define-constant ERR-INVALID-VALUATION (err u107))
(define-constant ERR-CHALLENGE-NOT-RESOLVED (err u108))
(define-constant ERR-ALREADY-CLAIMED (err u109))
(define-constant ERR-NOT-ORACLE (err u110))
(define-constant ERR-ORACLE-ALREADY-REGISTERED (err u111))
(define-constant ERR-INVALID-VOTE (err u112))

;; Protocol parameters
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-STAKE-AMOUNT u1000000) ;; 1 STX minimum stake
(define-constant VOTING-PERIOD u1440) ;; ~10 days in blocks (assuming ~10 min blocks)
(define-constant QUORUM-THRESHOLD u30) ;; 30% of oracles must vote
(define-constant APPROVAL-THRESHOLD u60) ;; 60% approval needed to pass
(define-constant ORACLE-REGISTRATION-FEE u5000000) ;; 5 STX to become an oracle

;; ============================================
;; DATA VARIABLES
;; ============================================

(define-data-var challenge-nonce uint u0)
(define-data-var total-oracles uint u0)
(define-data-var protocol-treasury uint u0)

;; ============================================
;; DATA MAPS
;; ============================================

;; Property challenge details
(define-map challenges
    { challenge-id: uint }
    {
        challenger: principal,
        property-id: (string-ascii 64),
        current-valuation: uint,
        proposed-valuation: uint,
        evidence-hash: (buff 32),
        stake-amount: uint,
        created-at: uint,
        voting-ends-at: uint,
        status: (string-ascii 20),
        votes-for: uint,
        votes-against: uint,
        total-voters: uint,
        final-valuation: uint
    }
)

;; Track votes by challenge and voter
(define-map votes
    { challenge-id: uint, voter: principal }
    {
        vote: bool,
        proposed-value: uint,
        voted-at: uint
    }
)

;; Oracle registry
(define-map oracles
    { oracle: principal }
    {
        registered-at: uint,
        reputation-score: uint,
        total-votes: uint,
        accurate-votes: uint,
        is-active: bool
    }
)

;; Track if challenger has claimed their reward/refund
(define-map challenge-claims
    { challenge-id: uint }
    { claimed: bool }
)

;; Property history tracking
(define-map property-history
    { property-id: (string-ascii 64) }
    {
        total-challenges: uint,
        successful-challenges: uint,
        last-challenge-id: uint,
        current-valuation: uint
    }
)

;; ============================================
;; PRIVATE FUNCTIONS
;; ============================================

;; Check if caller is an active oracle
(define-private (is-oracle (caller principal))
    (match (map-get? oracles { oracle: caller })
        oracle-data (get is-active oracle-data)
        false
    )
)

;; Calculate voting result
(define-private (calculate-result (votes-for uint) (votes-against uint) (total-voters uint) (total-oracles-count uint))
    (let (
        (total-votes (+ votes-for votes-against))
        (quorum-met (>= (* total-voters u100) (* total-oracles-count QUORUM-THRESHOLD)))
        (approval-rate (if (> total-votes u0)
                          (/ (* votes-for u100) total-votes)
                          u0))
    )
        {
            quorum-met: quorum-met,
            approved: (and quorum-met (>= approval-rate APPROVAL-THRESHOLD))
        }
    )
)

;; ============================================
;; PUBLIC FUNCTIONS
;; ============================================

;; Register as an oracle (fairness reviewer)
(define-public (register-oracle)
    (let (
        (caller tx-sender)
        (current-oracles (var-get total-oracles))
    )
        ;; Check if already registered
        (asserts! (is-none (map-get? oracles { oracle: caller })) ERR-ORACLE-ALREADY-REGISTERED)

        ;; Transfer registration fee
        (try! (stx-transfer? ORACLE-REGISTRATION-FEE caller (as-contract tx-sender)))

        ;; Register the oracle
        (map-set oracles
            { oracle: caller }
            {
                registered-at: stacks-block-height,
                reputation-score: u100,
                total-votes: u0,
                accurate-votes: u0,
                is-active: true
            }
        )

        ;; Update oracle count
        (var-set total-oracles (+ current-oracles u1))

        ;; Add fee to treasury
        (var-set protocol-treasury (+ (var-get protocol-treasury) ORACLE-REGISTRATION-FEE))

        (ok true)
    )
)

;; Submit a property assessment challenge
(define-public (submit-challenge
    (property-id (string-ascii 64))
    (current-valuation uint)
    (proposed-valuation uint)
    (evidence-hash (buff 32))
    (stake-amount uint))

    (let (
        (caller tx-sender)
        (challenge-id (+ (var-get challenge-nonce) u1))
        (voting-end (+ stacks-block-height VOTING-PERIOD))
    )
        ;; Validate inputs
        (asserts! (>= stake-amount MIN-STAKE-AMOUNT) ERR-INSUFFICIENT-STAKE)
        (asserts! (> proposed-valuation u0) ERR-INVALID-VALUATION)
        (asserts! (not (is-eq current-valuation proposed-valuation)) ERR-INVALID-VALUATION)

        ;; Transfer stake
        (try! (stx-transfer? stake-amount caller (as-contract tx-sender)))

        ;; Create the challenge
        (map-set challenges
            { challenge-id: challenge-id }
            {
                challenger: caller,
                property-id: property-id,
                current-valuation: current-valuation,
                proposed-valuation: proposed-valuation,
                evidence-hash: evidence-hash,
                stake-amount: stake-amount,
                created-at: stacks-block-height,
                voting-ends-at: voting-end,
                status: "active",
                votes-for: u0,
                votes-against: u0,
                total-voters: u0,
                final-valuation: u0
            }
        )

        ;; Update property history
        (match (map-get? property-history { property-id: property-id })
            existing-history
                (map-set property-history
                    { property-id: property-id }
                    {
                        total-challenges: (+ (get total-challenges existing-history) u1),
                        successful-challenges: (get successful-challenges existing-history),
                        last-challenge-id: challenge-id,
                        current-valuation: current-valuation
                    }
                )
            (map-set property-history
                { property-id: property-id }
                {
                    total-challenges: u1,
                    successful-challenges: u0,
                    last-challenge-id: challenge-id,
                    current-valuation: current-valuation
                }
            )
        )

        ;; Update nonce
        (var-set challenge-nonce challenge-id)

        (ok challenge-id)
    )
)

;; Oracle votes on a challenge
(define-public (vote-on-challenge (challenge-id uint) (support bool) (proposed-value uint))
    (let (
        (caller tx-sender)
        (challenge (unwrap! (map-get? challenges { challenge-id: challenge-id }) ERR-CHALLENGE-NOT-FOUND))
    )
        ;; Validate oracle status
        (asserts! (is-oracle caller) ERR-NOT-ORACLE)

        ;; Check voting is still open
        (asserts! (is-eq (get status challenge) "active") ERR-VOTING-CLOSED)
        (asserts! (<= stacks-block-height (get voting-ends-at challenge)) ERR-VOTING-CLOSED)

        ;; Check hasn't already voted
        (asserts! (is-none (map-get? votes { challenge-id: challenge-id, voter: caller })) ERR-ALREADY-VOTED)

        ;; Record vote
        (map-set votes
            { challenge-id: challenge-id, voter: caller }
            {
                vote: support,
                proposed-value: proposed-value,
                voted-at: stacks-block-height
            }
        )

        ;; Update challenge vote counts
        (map-set challenges
            { challenge-id: challenge-id }
            (merge challenge {
                votes-for: (if support (+ (get votes-for challenge) u1) (get votes-for challenge)),
                votes-against: (if support (get votes-against challenge) (+ (get votes-against challenge) u1)),
                total-voters: (+ (get total-voters challenge) u1)
            })
        )

        ;; Update oracle stats
        (match (map-get? oracles { oracle: caller })
            oracle-data
                (map-set oracles
                    { oracle: caller }
                    (merge oracle-data {
                        total-votes: (+ (get total-votes oracle-data) u1)
                    })
                )
            false
        )

        (ok true)
    )
)

;; Resolve a challenge after voting period ends
(define-public (resolve-challenge (challenge-id uint))
    (let (
        (challenge (unwrap! (map-get? challenges { challenge-id: challenge-id }) ERR-CHALLENGE-NOT-FOUND))
        (result (calculate-result
            (get votes-for challenge)
            (get votes-against challenge)
            (get total-voters challenge)
            (var-get total-oracles)))
        (final-val (if (get approved result)
                       (get proposed-valuation challenge)
                       (get current-valuation challenge)))
    )
        ;; Check voting period has ended
        (asserts! (> stacks-block-height (get voting-ends-at challenge)) ERR-VOTING-OPEN)
        (asserts! (is-eq (get status challenge) "active") ERR-VOTING-CLOSED)

        ;; Update challenge status
        (map-set challenges
            { challenge-id: challenge-id }
            (merge challenge {
                status: (if (get approved result) "approved" "rejected"),
                final-valuation: final-val
            })
        )

        ;; Update property history if approved
        (if (get approved result)
            (match (map-get? property-history { property-id: (get property-id challenge) })
                history
                    (map-set property-history
                        { property-id: (get property-id challenge) }
                        (merge history {
                            successful-challenges: (+ (get successful-challenges history) u1),
                            current-valuation: final-val
                        })
                    )
                false
            )
            false
        )

        (ok { approved: (get approved result), final-valuation: final-val })
    )
)

;; Challenger claims stake back (with bonus if approved, minus fee if rejected)
(define-public (claim-stake (challenge-id uint))
    (let (
        (challenge (unwrap! (map-get? challenges { challenge-id: challenge-id }) ERR-CHALLENGE-NOT-FOUND))
        (claim-status (default-to { claimed: false } (map-get? challenge-claims { challenge-id: challenge-id })))
        (is-approved (is-eq (get status challenge) "approved"))
        (stake (get stake-amount challenge))
        (return-amount (if is-approved
                          stake  ;; Full refund if approved
                          (/ (* stake u80) u100)))  ;; 80% refund if rejected, 20% to treasury
    )
        ;; Validate
        (asserts! (is-eq tx-sender (get challenger challenge)) ERR-NOT-AUTHORIZED)
        (asserts! (not (is-eq (get status challenge) "active")) ERR-CHALLENGE-NOT-RESOLVED)
        (asserts! (not (get claimed claim-status)) ERR-ALREADY-CLAIMED)

        ;; Mark as claimed
        (map-set challenge-claims { challenge-id: challenge-id } { claimed: true })

        ;; Transfer stake back
        (try! (as-contract (stx-transfer? return-amount tx-sender (get challenger challenge))))

        ;; Add penalty to treasury if rejected
        (if (not is-approved)
            (var-set protocol-treasury (+ (var-get protocol-treasury) (- stake return-amount)))
            true
        )

        (ok return-amount)
    )
)

;; Deactivate an oracle (admin only)
(define-public (deactivate-oracle (oracle-address principal))
    (let (
        (oracle-data (unwrap! (map-get? oracles { oracle: oracle-address }) ERR-NOT-ORACLE))
    )
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

        (map-set oracles
            { oracle: oracle-address }
            (merge oracle-data { is-active: false })
        )

        (var-set total-oracles (- (var-get total-oracles) u1))

        (ok true)
    )
)

;; ============================================
;; READ-ONLY FUNCTIONS
;; ============================================

;; Get challenge details
(define-read-only (get-challenge (challenge-id uint))
    (map-get? challenges { challenge-id: challenge-id })
)

;; Get vote details for a specific voter on a challenge
(define-read-only (get-vote (challenge-id uint) (voter principal))
    (map-get? votes { challenge-id: challenge-id, voter: voter })
)

;; Get oracle information
(define-read-only (get-oracle (oracle-address principal))
    (map-get? oracles { oracle: oracle-address })
)

;; Check if an address is an active oracle
(define-read-only (is-active-oracle (oracle-address principal))
    (is-oracle oracle-address)
)

;; Get property challenge history
(define-read-only (get-property-history (property-id (string-ascii 64)))
    (map-get? property-history { property-id: property-id })
)

;; Get total number of challenges
(define-read-only (get-total-challenges)
    (var-get challenge-nonce)
)

;; Get total number of active oracles
(define-read-only (get-total-oracles)
    (var-get total-oracles)
)

;; Get protocol treasury balance
(define-read-only (get-treasury-balance)
    (var-get protocol-treasury)
)

;; Check if challenge is in voting period
(define-read-only (is-voting-open (challenge-id uint))
    (match (map-get? challenges { challenge-id: challenge-id })
        challenge (and
            (is-eq (get status challenge) "active")
            (<= stacks-block-height (get voting-ends-at challenge)))
        false
    )
)

;; Get voting statistics for a challenge
(define-read-only (get-voting-stats (challenge-id uint))
    (match (map-get? challenges { challenge-id: challenge-id })
        challenge {
            votes-for: (get votes-for challenge),
            votes-against: (get votes-against challenge),
            total-voters: (get total-voters challenge),
            voting-ends-at: (get voting-ends-at challenge),
            status: (get status challenge)
        }
        {
            votes-for: u0,
            votes-against: u0,
            total-voters: u0,
            voting-ends-at: u0,
            status: "not-found"
        }
    )
)

;; Get protocol parameters
(define-read-only (get-protocol-params)
    {
        min-stake: MIN-STAKE-AMOUNT,
        voting-period: VOTING-PERIOD,
        quorum-threshold: QUORUM-THRESHOLD,
        approval-threshold: APPROVAL-THRESHOLD,
        oracle-registration-fee: ORACLE-REGISTRATION-FEE
    }
)

;; Check claim status
(define-read-only (get-claim-status (challenge-id uint))
    (default-to { claimed: false } (map-get? challenge-claims { challenge-id: challenge-id }))
)
