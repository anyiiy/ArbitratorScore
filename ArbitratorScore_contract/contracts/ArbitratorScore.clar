;; title: ArbitratorScore
;; version: 1.0.0
;; summary: Arbitrator reputation oracle for blockchain arbitration
;; description: Tracks dispute resolution impartiality, precedent consistency,
;;              and party satisfaction across blockchain arbitration cases.

;; ==========================================
;; CONSTANTS
;; ==========================================

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ARBITRATOR-NOT-FOUND (err u101))
(define-constant ERR-CASE-NOT-FOUND (err u102))
(define-constant ERR-CASE-ALREADY-EXISTS (err u103))
(define-constant ERR-CASE-NOT-RESOLVED (err u104))
(define-constant ERR-CASE-ALREADY-RESOLVED (err u105))
(define-constant ERR-INVALID-SCORE (err u106))
(define-constant ERR-INVALID-PARTY (err u107))
(define-constant ERR-ALREADY-RATED (err u108))
(define-constant ERR-NOT-CASE-PARTY (err u109))
(define-constant ERR-ARBITRATOR-EXISTS (err u110))
(define-constant ERR-SELF-ASSIGNMENT (err u111))

;; Score bounds (0-100 scale)
(define-constant MIN-SCORE u0)
(define-constant MAX-SCORE u100)

;; Weights for composite score calculation (must sum to 100)
(define-constant WEIGHT-IMPARTIALITY u40)
(define-constant WEIGHT-PRECEDENT u30)
(define-constant WEIGHT-SATISFACTION u30)

;; ==========================================
;; DATA VARIABLES
;; ==========================================

;; Track total registered arbitrators
(define-data-var total-arbitrators uint u0)

;; Track total cases
(define-data-var total-cases uint u0)

;; ==========================================
;; DATA MAPS
;; ==========================================

;; Arbitrator profile and aggregate scores
(define-map arbitrators
    principal
    {
        registered-at: uint,
        total-cases: uint,
        resolved-cases: uint,
        impartiality-score: uint,      ;; Average impartiality (0-100)
        precedent-score: uint,          ;; Average precedent consistency (0-100)
        satisfaction-score: uint,       ;; Average party satisfaction (0-100)
        composite-score: uint,          ;; Weighted composite score (0-100)
        active: bool
    }
)

;; Case details
(define-map cases
    uint  ;; case-id
    {
        arbitrator: principal,
        party-a: principal,
        party-b: principal,
        case-type: (string-ascii 64),
        created-at: uint,
        resolved-at: uint,
        outcome: (string-ascii 32),     ;; "party-a", "party-b", "split", "dismissed"
        is-resolved: bool
    }
)

;; Precedent tracking - links similar cases
(define-map case-precedents
    uint  ;; case-id
    {
        precedent-case-id: uint,
        consistency-score: uint         ;; How consistent with precedent (0-100)
    }
)

;; Party satisfaction ratings for a case
(define-map case-ratings
    { case-id: uint, rater: principal }
    {
        satisfaction: uint,             ;; 0-100
        impartiality-perceived: uint,   ;; 0-100
        rated-at: uint
    }
)

;; Track if a party has rated a case
(define-map party-rated
    { case-id: uint, party: principal }
    bool
)

;; Authorized score submitters (oracles/validators)
(define-map authorized-submitters
    principal
    bool
)

;; ==========================================
;; AUTHORIZATION FUNCTIONS
;; ==========================================

;; Check if caller is contract owner
(define-private (is-owner)
    (is-eq tx-sender CONTRACT-OWNER)
)

;; Check if caller is authorized submitter
(define-private (is-authorized-submitter)
    (default-to false (map-get? authorized-submitters tx-sender))
)

;; ==========================================
;; ADMIN FUNCTIONS
;; ==========================================

;; Add authorized submitter
(define-public (add-authorized-submitter (submitter principal))
    (begin
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (ok (map-set authorized-submitters submitter true))
    )
)

;; Remove authorized submitter
(define-public (remove-authorized-submitter (submitter principal))
    (begin
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (ok (map-delete authorized-submitters submitter))
    )
)

;; ==========================================
;; ARBITRATOR MANAGEMENT
;; ==========================================

;; Register a new arbitrator
(define-public (register-arbitrator (arbitrator principal))
    (begin
        (asserts! (or (is-owner) (is-authorized-submitter)) ERR-NOT-AUTHORIZED)
        (asserts! (is-none (map-get? arbitrators arbitrator)) ERR-ARBITRATOR-EXISTS)
        (map-set arbitrators arbitrator {
            registered-at: stacks-block-height,
            total-cases: u0,
            resolved-cases: u0,
            impartiality-score: u50,    ;; Start with neutral score
            precedent-score: u50,
            satisfaction-score: u50,
            composite-score: u50,
            active: true
        })
        (var-set total-arbitrators (+ (var-get total-arbitrators) u1))
        (ok true)
    )
)

;; Deactivate an arbitrator
(define-public (deactivate-arbitrator (arbitrator principal))
    (let ((arb-data (unwrap! (map-get? arbitrators arbitrator) ERR-ARBITRATOR-NOT-FOUND)))
        (asserts! (or (is-owner) (is-authorized-submitter)) ERR-NOT-AUTHORIZED)
        (ok (map-set arbitrators arbitrator (merge arb-data { active: false })))
    )
)

;; Reactivate an arbitrator
(define-public (reactivate-arbitrator (arbitrator principal))
    (let ((arb-data (unwrap! (map-get? arbitrators arbitrator) ERR-ARBITRATOR-NOT-FOUND)))
        (asserts! (or (is-owner) (is-authorized-submitter)) ERR-NOT-AUTHORIZED)
        (ok (map-set arbitrators arbitrator (merge arb-data { active: true })))
    )
)

;; ==========================================
;; CASE MANAGEMENT
;; ==========================================

;; Create a new arbitration case
(define-public (create-case
    (case-id uint)
    (arbitrator principal)
    (party-a principal)
    (party-b principal)
    (case-type (string-ascii 64)))
    (let ((arb-data (unwrap! (map-get? arbitrators arbitrator) ERR-ARBITRATOR-NOT-FOUND)))
        (asserts! (or (is-owner) (is-authorized-submitter)) ERR-NOT-AUTHORIZED)
        (asserts! (is-none (map-get? cases case-id)) ERR-CASE-ALREADY-EXISTS)
        (asserts! (not (is-eq arbitrator party-a)) ERR-SELF-ASSIGNMENT)
        (asserts! (not (is-eq arbitrator party-b)) ERR-SELF-ASSIGNMENT)

        ;; Create case
        (map-set cases case-id {
            arbitrator: arbitrator,
            party-a: party-a,
            party-b: party-b,
            case-type: case-type,
            created-at: stacks-block-height,
            resolved-at: u0,
            outcome: "",
            is-resolved: false
        })

        ;; Update arbitrator case count
        (map-set arbitrators arbitrator
            (merge arb-data { total-cases: (+ (get total-cases arb-data) u1) }))

        (var-set total-cases (+ (var-get total-cases) u1))
        (ok case-id)
    )
)

;; Resolve a case with outcome
(define-public (resolve-case
    (case-id uint)
    (outcome (string-ascii 32)))
    (let (
        (case-data (unwrap! (map-get? cases case-id) ERR-CASE-NOT-FOUND))
        (arb-data (unwrap! (map-get? arbitrators (get arbitrator case-data)) ERR-ARBITRATOR-NOT-FOUND))
    )
        (asserts! (or (is-owner) (is-authorized-submitter)) ERR-NOT-AUTHORIZED)
        (asserts! (not (get is-resolved case-data)) ERR-CASE-ALREADY-RESOLVED)

        ;; Update case as resolved
        (map-set cases case-id
            (merge case-data {
                resolved-at: stacks-block-height,
                outcome: outcome,
                is-resolved: true
            }))

        ;; Update arbitrator resolved count
        (map-set arbitrators (get arbitrator case-data)
            (merge arb-data { resolved-cases: (+ (get resolved-cases arb-data) u1) }))

        (ok true)
    )
)

;; ==========================================
;; SCORING FUNCTIONS
;; ==========================================

;; Submit precedent consistency score for a case
(define-public (submit-precedent-score
    (case-id uint)
    (precedent-case-id uint)
    (consistency-score uint))
    (let (
        (case-data (unwrap! (map-get? cases case-id) ERR-CASE-NOT-FOUND))
        (precedent-data (unwrap! (map-get? cases precedent-case-id) ERR-CASE-NOT-FOUND))
    )
        (asserts! (or (is-owner) (is-authorized-submitter)) ERR-NOT-AUTHORIZED)
        (asserts! (get is-resolved case-data) ERR-CASE-NOT-RESOLVED)
        (asserts! (<= consistency-score MAX-SCORE) ERR-INVALID-SCORE)

        ;; Store precedent link
        (map-set case-precedents case-id {
            precedent-case-id: precedent-case-id,
            consistency-score: consistency-score
        })

        ;; Update arbitrator's precedent score
        (update-arbitrator-precedent-score (get arbitrator case-data) consistency-score)
    )
)

;; Party submits satisfaction rating for a resolved case
(define-public (submit-party-rating
    (case-id uint)
    (satisfaction uint)
    (impartiality-perceived uint))
    (let (
        (case-data (unwrap! (map-get? cases case-id) ERR-CASE-NOT-FOUND))
        (is-party-a (is-eq tx-sender (get party-a case-data)))
        (is-party-b (is-eq tx-sender (get party-b case-data)))
    )
        (asserts! (get is-resolved case-data) ERR-CASE-NOT-RESOLVED)
        (asserts! (or is-party-a is-party-b) ERR-NOT-CASE-PARTY)
        (asserts! (<= satisfaction MAX-SCORE) ERR-INVALID-SCORE)
        (asserts! (<= impartiality-perceived MAX-SCORE) ERR-INVALID-SCORE)
        (asserts! (is-none (map-get? party-rated { case-id: case-id, party: tx-sender })) ERR-ALREADY-RATED)

        ;; Store rating
        (map-set case-ratings
            { case-id: case-id, rater: tx-sender }
            {
                satisfaction: satisfaction,
                impartiality-perceived: impartiality-perceived,
                rated-at: stacks-block-height
            })

        ;; Mark as rated
        (map-set party-rated { case-id: case-id, party: tx-sender } true)

        ;; Update arbitrator scores
        (try! (update-arbitrator-satisfaction-score (get arbitrator case-data) satisfaction))
        (update-arbitrator-impartiality-score (get arbitrator case-data) impartiality-perceived)
    )
)

;; ==========================================
;; PRIVATE SCORE UPDATE FUNCTIONS
;; ==========================================

;; Update arbitrator's precedent consistency score (rolling average)
(define-private (update-arbitrator-precedent-score (arbitrator principal) (new-score uint))
    (let (
        (arb-data (unwrap! (map-get? arbitrators arbitrator) ERR-ARBITRATOR-NOT-FOUND))
        (current-score (get precedent-score arb-data))
        (resolved (get resolved-cases arb-data))
        ;; Calculate weighted average: ((current * resolved) + new) / (resolved + 1)
        (updated-score (/ (+ (* current-score resolved) new-score) (+ resolved u1)))
    )
        (map-set arbitrators arbitrator
            (merge arb-data { precedent-score: updated-score }))
        (update-composite-score arbitrator)
    )
)

;; Update arbitrator's satisfaction score (rolling average)
(define-private (update-arbitrator-satisfaction-score (arbitrator principal) (new-score uint))
    (let (
        (arb-data (unwrap! (map-get? arbitrators arbitrator) ERR-ARBITRATOR-NOT-FOUND))
        (current-score (get satisfaction-score arb-data))
        (resolved (get resolved-cases arb-data))
        (updated-score (/ (+ (* current-score resolved) new-score) (+ resolved u1)))
    )
        (map-set arbitrators arbitrator
            (merge arb-data { satisfaction-score: updated-score }))
        (update-composite-score arbitrator)
    )
)

;; Update arbitrator's impartiality score (rolling average)
(define-private (update-arbitrator-impartiality-score (arbitrator principal) (new-score uint))
    (let (
        (arb-data (unwrap! (map-get? arbitrators arbitrator) ERR-ARBITRATOR-NOT-FOUND))
        (current-score (get impartiality-score arb-data))
        (resolved (get resolved-cases arb-data))
        (updated-score (/ (+ (* current-score resolved) new-score) (+ resolved u1)))
    )
        (map-set arbitrators arbitrator
            (merge arb-data { impartiality-score: updated-score }))
        (update-composite-score arbitrator)
    )
)

;; Calculate and update composite score
(define-private (update-composite-score (arbitrator principal))
    (let (
        (arb-data (unwrap! (map-get? arbitrators arbitrator) ERR-ARBITRATOR-NOT-FOUND))
        (impartiality (get impartiality-score arb-data))
        (precedent (get precedent-score arb-data))
        (satisfaction (get satisfaction-score arb-data))
        ;; Weighted average: (imp*40 + prec*30 + sat*30) / 100
        (composite (/ (+ (+ (* impartiality WEIGHT-IMPARTIALITY)
                           (* precedent WEIGHT-PRECEDENT))
                        (* satisfaction WEIGHT-SATISFACTION))
                     u100))
    )
        (ok (map-set arbitrators arbitrator
            (merge arb-data { composite-score: composite })))
    )
)

;; ==========================================
;; READ-ONLY FUNCTIONS
;; ==========================================

;; Get arbitrator profile
(define-read-only (get-arbitrator (arbitrator principal))
    (map-get? arbitrators arbitrator)
)

;; Get arbitrator composite score
(define-read-only (get-arbitrator-score (arbitrator principal))
    (match (map-get? arbitrators arbitrator)
        arb-data (some (get composite-score arb-data))
        none
    )
)

;; Get arbitrator detailed scores
(define-read-only (get-arbitrator-detailed-scores (arbitrator principal))
    (match (map-get? arbitrators arbitrator)
        arb-data (some {
            impartiality: (get impartiality-score arb-data),
            precedent: (get precedent-score arb-data),
            satisfaction: (get satisfaction-score arb-data),
            composite: (get composite-score arb-data)
        })
        none
    )
)

;; Get case details
(define-read-only (get-case (case-id uint))
    (map-get? cases case-id)
)

;; Get case precedent info
(define-read-only (get-case-precedent (case-id uint))
    (map-get? case-precedents case-id)
)

;; Get party rating for a case
(define-read-only (get-party-rating (case-id uint) (rater principal))
    (map-get? case-ratings { case-id: case-id, rater: rater })
)

;; Check if party has rated a case
(define-read-only (has-party-rated (case-id uint) (party principal))
    (default-to false (map-get? party-rated { case-id: case-id, party: party }))
)

;; Get total arbitrators count
(define-read-only (get-total-arbitrators)
    (var-get total-arbitrators)
)

;; Get total cases count
(define-read-only (get-total-cases)
    (var-get total-cases)
)

;; Check if address is authorized submitter
(define-read-only (is-submitter-authorized (submitter principal))
    (default-to false (map-get? authorized-submitters submitter))
)

;; Get contract owner
(define-read-only (get-contract-owner)
    CONTRACT-OWNER
)

;; Check if arbitrator is active
(define-read-only (is-arbitrator-active (arbitrator principal))
    (match (map-get? arbitrators arbitrator)
        arb-data (get active arb-data)
        false
    )
)

;; Get arbitrator statistics
(define-read-only (get-arbitrator-stats (arbitrator principal))
    (match (map-get? arbitrators arbitrator)
        arb-data (some {
            total-cases: (get total-cases arb-data),
            resolved-cases: (get resolved-cases arb-data),
            resolution-rate: (if (> (get total-cases arb-data) u0)
                                (/ (* (get resolved-cases arb-data) u100) (get total-cases arb-data))
                                u0)
        })
        none
    )
)
