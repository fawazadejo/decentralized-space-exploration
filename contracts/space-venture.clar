;; Space Venture Contract
;; Decentralized space exploration through community crowdfunding and shared discovery ownership

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-MISSION-NOT-FOUND (err u101))
(define-constant ERR-MISSION-NOT-ACTIVE (err u102))
(define-constant ERR-INSUFFICIENT-FUNDS (err u103))
(define-constant ERR-FUNDING-COMPLETE (err u104))
(define-constant ERR-MISSION-NOT-FUNDED (err u105))
(define-constant ERR-DISCOVERY-NOT-FOUND (err u106))
(define-constant ERR-INVALID-AMOUNT (err u107))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u108))
(define-constant ERR-ALREADY-VOTED (err u109))
(define-constant ERR-INSUFFICIENT-TOKENS (err u110))
(define-constant ERR-MILESTONE-NOT-READY (err u111))
(define-constant ERR-RESOURCE-CLAIM-INVALID (err u112))

;; Data Variables
(define-data-var mission-counter uint u0)
(define-data-var discovery-counter uint u0)
(define-data-var proposal-counter uint u0)
(define-data-var resource-counter uint u0)

;; Mission Management Maps
(define-map missions
    { mission-id: uint }
    {
        name: (string-ascii 100),
        description: (string-ascii 500),
        organizer: principal,
        funding-goal: uint,
        current-funding: uint,
        token-supply: uint,
        mission-type: (string-ascii 50),
        target-destination: (string-ascii 100),
        estimated-duration: uint,
        launch-date: uint,
        status: (string-ascii 20),
        created-at: uint,
        funding-deadline: uint
    }
)

(define-map mission-contributors
    { mission-id: uint, contributor: principal }
    {
        amount-contributed: uint,
        tokens-earned: uint,
        contribution-date: uint
    }
)

(define-map mission-tokens
    { mission-id: uint, holder: principal }
    { token-balance: uint }
)

;; Discovery and Data Management Maps
(define-map discoveries
    { discovery-id: uint }
    {
        mission-id: uint,
        discovery-type: (string-ascii 50),
        title: (string-ascii 100),
        description: (string-ascii 500),
        data-hash: (buff 32),
        commercial-value: uint,
        access-level: (string-ascii 20),
        discoverer: principal,
        discovery-date: uint,
        verified: bool
    }
)

(define-map data-access-rights
    { mission-id: uint, user: principal }
    {
        access-level: (string-ascii 20),
        data-downloads: uint,
        last-access: uint
    }
)

(define-map scientific-contributions
    { mission-id: uint, contributor: principal }
    {
        contribution-type: (string-ascii 50),
        contribution-hash: (buff 32),
        peer-reviews: uint,
        verified: bool,
        reward-tokens: uint
    }
)

;; Resource Extraction and Rights Maps
(define-map resource-claims
    { resource-id: uint }
    {
        mission-id: uint,
        resource-type: (string-ascii 50),
        location: (string-ascii 100),
        estimated-value: uint,
        extraction-cost: uint,
        claim-status: (string-ascii 20),
        claimed-by: principal,
        claim-date: uint
    }
)

(define-map resource-rights
    { mission-id: uint, resource-id: uint, holder: principal }
    {
        ownership-percentage: uint,
        voting-weight: uint,
        profit-share: uint
    }
)

;; Governance and Voting Maps
(define-map governance-proposals
    { proposal-id: uint }
    {
        mission-id: uint,
        proposer: principal,
        proposal-type: (string-ascii 30),
        title: (string-ascii 100),
        description: (string-ascii 500),
        target-value: uint,
        votes-for: uint,
        votes-against: uint,
        voting-deadline: uint,
        executed: bool,
        created-at: uint
    }
)

(define-map user-votes
    { proposal-id: uint, voter: principal }
    { vote: bool, voting-power: uint, timestamp: uint }
)

;; Mission Progress and Milestones Maps
(define-map mission-milestones
    { mission-id: uint, milestone-id: uint }
    {
        title: (string-ascii 100),
        description: (string-ascii 300),
        funding-release: uint,
        completion-date: uint,
        status: (string-ascii 20),
        verification-required: bool
    }
)

;; Public Functions

;; Create a new space mission
(define-public (create-mission
    (name (string-ascii 100))
    (description (string-ascii 500))
    (funding-goal uint)
    (mission-type (string-ascii 50))
    (target-destination (string-ascii 100))
    (estimated-duration uint)
    (funding-duration uint)
)
    (let 
        (
            (new-mission-id (+ (var-get mission-counter) u1))
            (organizer tx-sender)
            (token-supply (/ funding-goal u10)) ;; 1 token per 10 funding units
        )
        ;; Create mission record
        (map-set missions
            { mission-id: new-mission-id }
            {
                name: name,
                description: description,
                organizer: organizer,
                funding-goal: funding-goal,
                current-funding: u0,
                token-supply: token-supply,
                mission-type: mission-type,
                target-destination: target-destination,
                estimated-duration: estimated-duration,
                launch-date: u0,
                status: "funding",
                created-at: block-height,
                funding-deadline: (+ block-height funding-duration)
            }
        )
        
        ;; Create initial milestones
        (map-set mission-milestones
            { mission-id: new-mission-id, milestone-id: u1 }
            {
                title: "Mission Planning Complete",
                description: "Detailed mission plan and resource allocation finalized",
                funding-release: (/ funding-goal u4), ;; 25% release
                completion-date: u0,
                status: "pending",
                verification-required: true
            }
        )
        
        (map-set mission-milestones
            { mission-id: new-mission-id, milestone-id: u2 }
            {
                title: "Launch Preparation",
                description: "Mission hardware prepared and launch systems ready",
                funding-release: (/ funding-goal u4), ;; 25% release
                completion-date: u0,
                status: "pending",
                verification-required: true
            }
        )
        
        (var-set mission-counter new-mission-id)
        (ok new-mission-id)
    )
)

;; Contribute to a mission
(define-public (contribute-to-mission
    (mission-id uint)
    (contribution-amount uint)
)
    (let 
        (
            (mission (unwrap! (map-get? missions { mission-id: mission-id }) ERR-MISSION-NOT-FOUND))
            (contributor tx-sender)
            (tokens-to-award (/ contribution-amount u10))
            (current-contribution (default-to 
                { amount-contributed: u0, tokens-earned: u0, contribution-date: u0 }
                (map-get? mission-contributors { mission-id: mission-id, contributor: contributor })
            ))
        )
        (asserts! (is-eq (get status mission) "funding") ERR-MISSION-NOT-ACTIVE)
        (asserts! (< block-height (get funding-deadline mission)) ERR-FUNDING-COMPLETE)
        (asserts! (<= (+ (get current-funding mission) contribution-amount) (get funding-goal mission)) ERR-FUNDING-COMPLETE)
        (asserts! (> contribution-amount u0) ERR-INVALID-AMOUNT)
        
        ;; Update mission funding
        (map-set missions
            { mission-id: mission-id }
            (merge mission { current-funding: (+ (get current-funding mission) contribution-amount) })
        )
        
        ;; Record contribution
        (map-set mission-contributors
            { mission-id: mission-id, contributor: contributor }
            {
                amount-contributed: (+ (get amount-contributed current-contribution) contribution-amount),
                tokens-earned: (+ (get tokens-earned current-contribution) tokens-to-award),
                contribution-date: block-height
            }
        )
        
        ;; Award mission tokens
        (let 
            (
                (current-tokens (default-to u0 (get token-balance (map-get? mission-tokens { mission-id: mission-id, holder: contributor }))))
            )
            (map-set mission-tokens
                { mission-id: mission-id, holder: contributor }
                { token-balance: (+ current-tokens tokens-to-award) }
            )
        )
        
        ;; Check if funding goal reached
        (if (>= (+ (get current-funding mission) contribution-amount) (get funding-goal mission))
            (map-set missions
                { mission-id: mission-id }
                (merge (unwrap-panic (map-get? missions { mission-id: mission-id })) { status: "funded" })
            )
            false
        )
        
        (ok tokens-to-award)
    )
)

;; Record a scientific discovery
(define-public (record-discovery
    (mission-id uint)
    (discovery-type (string-ascii 50))
    (title (string-ascii 100))
    (description (string-ascii 500))
    (data-hash (buff 32))
    (commercial-value uint)
)
    (let 
        (
            (new-discovery-id (+ (var-get discovery-counter) u1))
            (mission (unwrap! (map-get? missions { mission-id: mission-id }) ERR-MISSION-NOT-FOUND))
            (discoverer tx-sender)
        )
        ;; Verify mission organizer or authorized contributor
        (asserts! 
            (or 
                (is-eq discoverer (get organizer mission))
                (> (get-token-balance mission-id discoverer) u0)
            ) 
            ERR-NOT-AUTHORIZED
        )
        
        ;; Record discovery
        (map-set discoveries
            { discovery-id: new-discovery-id }
            {
                mission-id: mission-id,
                discovery-type: discovery-type,
                title: title,
                description: description,
                data-hash: data-hash,
                commercial-value: commercial-value,
                access-level: "token-holders",
                discoverer: discoverer,
                discovery-date: block-height,
                verified: false
            }
        )
        
        (var-set discovery-counter new-discovery-id)
        (ok new-discovery-id)
    )
)

;; Claim resource extraction rights
(define-public (claim-resource-rights
    (mission-id uint)
    (resource-type (string-ascii 50))
    (location (string-ascii 100))
    (estimated-value uint)
    (extraction-cost uint)
)
    (let 
        (
            (new-resource-id (+ (var-get resource-counter) u1))
            (mission (unwrap! (map-get? missions { mission-id: mission-id }) ERR-MISSION-NOT-FOUND))
            (claimant tx-sender)
            (token-balance (get-token-balance mission-id claimant))
        )
        (asserts! (> token-balance u0) ERR-INSUFFICIENT-TOKENS)
        (asserts! (or (is-eq (get status mission) "active") (is-eq (get status mission) "completed")) ERR-MISSION-NOT-ACTIVE)
        
        ;; Record resource claim
        (map-set resource-claims
            { resource-id: new-resource-id }
            {
                mission-id: mission-id,
                resource-type: resource-type,
                location: location,
                estimated-value: estimated-value,
                extraction-cost: extraction-cost,
                claim-status: "pending",
                claimed-by: claimant,
                claim-date: block-height
            }
        )
        
        ;; Set initial resource rights based on token ownership
        (let 
            (
                (mission-data (unwrap-panic (map-get? missions { mission-id: mission-id })))
                (ownership-percentage (/ (* token-balance u100) (get token-supply mission-data)))
            )
            (map-set resource-rights
                { mission-id: mission-id, resource-id: new-resource-id, holder: claimant }
                {
                    ownership-percentage: ownership-percentage,
                    voting-weight: token-balance,
                    profit-share: ownership-percentage
                }
            )
        )
        
        (var-set resource-counter new-resource-id)
        (ok new-resource-id)
    )
)

;; Create governance proposal
(define-public (create-governance-proposal
    (mission-id uint)
    (proposal-type (string-ascii 30))
    (title (string-ascii 100))
    (description (string-ascii 500))
    (target-value uint)
    (voting-duration uint)
)
    (let 
        (
            (new-proposal-id (+ (var-get proposal-counter) u1))
            (proposer tx-sender)
            (mission (unwrap! (map-get? missions { mission-id: mission-id }) ERR-MISSION-NOT-FOUND))
        )
        (asserts! (> (get-token-balance mission-id proposer) u0) ERR-INSUFFICIENT-TOKENS)
        
        (map-set governance-proposals
            { proposal-id: new-proposal-id }
            {
                mission-id: mission-id,
                proposer: proposer,
                proposal-type: proposal-type,
                title: title,
                description: description,
                target-value: target-value,
                votes-for: u0,
                votes-against: u0,
                voting-deadline: (+ block-height voting-duration),
                executed: false,
                created-at: block-height
            }
        )
        
        (var-set proposal-counter new-proposal-id)
        (ok new-proposal-id)
    )
)

;; Vote on governance proposal
(define-public (vote-on-proposal
    (proposal-id uint)
    (vote bool)
)
    (let 
        (
            (proposal (unwrap! (map-get? governance-proposals { proposal-id: proposal-id }) ERR-PROPOSAL-NOT-FOUND))
            (voter tx-sender)
            (voting-power (get-token-balance (get mission-id proposal) voter))
        )
        (asserts! (> voting-power u0) ERR-INSUFFICIENT-TOKENS)
        (asserts! (< block-height (get voting-deadline proposal)) ERR-PROPOSAL-NOT-FOUND)
        (asserts! (is-none (map-get? user-votes { proposal-id: proposal-id, voter: voter })) ERR-ALREADY-VOTED)
        
        ;; Record vote
        (map-set user-votes
            { proposal-id: proposal-id, voter: voter }
            { vote: vote, voting-power: voting-power, timestamp: block-height }
        )
        
        ;; Update proposal vote counts
        (if vote
            (map-set governance-proposals
                { proposal-id: proposal-id }
                (merge proposal { votes-for: (+ (get votes-for proposal) voting-power) })
            )
            (map-set governance-proposals
                { proposal-id: proposal-id }
                (merge proposal { votes-against: (+ (get votes-against proposal) voting-power) })
            )
        )
        (ok true)
    )
)

;; Release milestone funding
(define-public (release-milestone-funding
    (mission-id uint)
    (milestone-id uint)
)
    (let 
        (
            (mission (unwrap! (map-get? missions { mission-id: mission-id }) ERR-MISSION-NOT-FOUND))
            (milestone (unwrap! (map-get? mission-milestones { mission-id: mission-id, milestone-id: milestone-id }) ERR-MILESTONE-NOT-READY))
        )
        (asserts! (is-eq tx-sender (get organizer mission)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status milestone) "completed") ERR-MILESTONE-NOT-READY)
        
        ;; Update milestone status to funded
        (map-set mission-milestones
            { mission-id: mission-id, milestone-id: milestone-id }
            (merge milestone { status: "funded" })
        )
        
        (ok (get funding-release milestone))
    )
)

;; Read-only Functions

;; Get mission information
(define-read-only (get-mission (mission-id uint))
    (map-get? missions { mission-id: mission-id })
)

;; Get user's token balance for a mission
(define-read-only (get-token-balance (mission-id uint) (holder principal))
    (default-to u0 (get token-balance (map-get? mission-tokens { mission-id: mission-id, holder: holder })))
)

;; Get contribution information
(define-read-only (get-contribution (mission-id uint) (contributor principal))
    (map-get? mission-contributors { mission-id: mission-id, contributor: contributor })
)

;; Get discovery information
(define-read-only (get-discovery (discovery-id uint))
    (map-get? discoveries { discovery-id: discovery-id })
)

;; Get resource claim information
(define-read-only (get-resource-claim (resource-id uint))
    (map-get? resource-claims { resource-id: resource-id })
)

;; Get governance proposal
(define-read-only (get-proposal (proposal-id uint))
    (map-get? governance-proposals { proposal-id: proposal-id })
)

;; Get data access rights
(define-read-only (get-data-access (mission-id uint) (user principal))
    (map-get? data-access-rights { mission-id: mission-id, user: user })
)

;; Get resource ownership rights
(define-read-only (get-resource-rights (mission-id uint) (resource-id uint) (holder principal))
    (map-get? resource-rights { mission-id: mission-id, resource-id: resource-id, holder: holder })
)

;; Get mission milestone
(define-read-only (get-milestone (mission-id uint) (milestone-id uint))
    (map-get? mission-milestones { mission-id: mission-id, milestone-id: milestone-id })
)

;; Private Helper Functions

;; Calculate token distribution based on contribution
(define-private (calculate-token-distribution (contribution uint) (funding-goal uint) (token-supply uint))
    (/ (* contribution token-supply) funding-goal)
)


;; title: space-venture
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

