;; title: NeighborGov
;; version: 1.0.0
;; summary: Local democracy contract for transparent community decision-making
;; description: HOA-alternative governance through tokenized neighborhood voting and fund allocation

;; traits
;;

;; token definitions
;; Governance token for voting power
(define-fungible-token neighbor-token)

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-NOT-MEMBER (err u101))
(define-constant ERR-ALREADY-MEMBER (err u102))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u103))
(define-constant ERR-PROPOSAL-EXPIRED (err u104))
(define-constant ERR-ALREADY-VOTED (err u105))
(define-constant ERR-INSUFFICIENT-FUNDS (err u106))
(define-constant ERR-PROPOSAL-NOT-PASSED (err u107))
(define-constant ERR-ALREADY-EXECUTED (err u108))
(define-constant ERR-VOTING-ACTIVE (err u109))
(define-constant ERR-INVALID-AMOUNT (err u110))
(define-constant ERR-PROPOSAL-ACTIVE (err u111))

;; Governance parameters
(define-constant VOTING-PERIOD u144) ;; ~1 day in blocks (assuming 10 min blocks)
(define-constant QUORUM-PERCENTAGE u20) ;; 20% of total members must vote
(define-constant APPROVAL-THRESHOLD u51) ;; 51% approval needed to pass
(define-constant INITIAL-TOKEN-GRANT u100) ;; Tokens granted to new members
(define-constant MAX-PROPOSAL-TITLE-LENGTH u100)
(define-constant MAX-PROPOSAL-DESCRIPTION-LENGTH u500)

;; data vars
(define-data-var proposal-counter uint u0)
(define-data-var total-members uint u0)
(define-data-var treasury-balance uint u0)
(define-data-var governance-paused bool false)

;; data maps
;; Member registry
(define-map members
    principal
    {
        joined-at: uint,
        reputation: uint,
        proposals-created: uint,
        votes-cast: uint,
        is-active: bool
    }
)

;; Proposals for community decisions
(define-map proposals
    uint
    {
        creator: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        proposal-type: (string-ascii 20),
        amount-requested: uint,
        recipient: (optional principal),
        created-at: uint,
        end-block: uint,
        votes-for: uint,
        votes-against: uint,
        total-voters: uint,
        status: (string-ascii 20),
        executed: bool
    }
)

;; Track individual votes
(define-map votes
    { proposal-id: uint, voter: principal }
    {
        vote: bool,
        weight: uint,
        voted-at: uint
    }
)

;; Delegate voting power
(define-map delegations
    principal
    principal
)

;; public functions

;; Join the neighborhood governance
(define-public (join-neighborhood)
    (let
        (
            (caller tx-sender)
            (current-members (var-get total-members))
        )
        ;; Check not already a member
        (asserts! (is-none (map-get? members caller)) ERR-ALREADY-MEMBER)

        ;; Add member to registry
        (map-set members caller {
            joined-at: stacks-block-height,
            reputation: u100,
            proposals-created: u0,
            votes-cast: u0,
            is-active: true
        })

        ;; Mint governance tokens
        (try! (ft-mint? neighbor-token INITIAL-TOKEN-GRANT caller))

        ;; Update total members
        (var-set total-members (+ current-members u1))

        (ok true)
    )
)

;; Create a new proposal
(define-public (create-proposal
    (title (string-ascii 100))
    (description (string-ascii 500))
    (proposal-type (string-ascii 20))
    (amount-requested uint)
    (recipient (optional principal)))
    (let
        (
            (caller tx-sender)
            (proposal-id (+ (var-get proposal-counter) u1))
            (member-data (unwrap! (map-get? members caller) ERR-NOT-MEMBER))
            (end-block (+ stacks-block-height VOTING-PERIOD))
        )
        ;; Verify member is active
        (asserts! (get is-active member-data) ERR-NOT-MEMBER)
        (asserts! (not (var-get governance-paused)) ERR-NOT-AUTHORIZED)

        ;; Create the proposal
        (map-set proposals proposal-id {
            creator: caller,
            title: title,
            description: description,
            proposal-type: proposal-type,
            amount-requested: amount-requested,
            recipient: recipient,
            created-at: stacks-block-height,
            end-block: end-block,
            votes-for: u0,
            votes-against: u0,
            total-voters: u0,
            status: "active",
            executed: false
        })

        ;; Update member stats
        (map-set members caller (merge member-data {
            proposals-created: (+ (get proposals-created member-data) u1)
        }))

        ;; Update proposal counter
        (var-set proposal-counter proposal-id)

        (ok proposal-id)
    )
)

;; Cast a vote on a proposal
(define-public (cast-vote (proposal-id uint) (vote-for bool))
    (let
        (
            (caller tx-sender)
            (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (member-data (unwrap! (map-get? members caller) ERR-NOT-MEMBER))
            (voter-weight (ft-get-balance neighbor-token caller))
        )
        ;; Verify member is active
        (asserts! (get is-active member-data) ERR-NOT-MEMBER)

        ;; Check proposal is still active
        (asserts! (is-eq (get status proposal) "active") ERR-PROPOSAL-EXPIRED)
        (asserts! (<= stacks-block-height (get end-block proposal)) ERR-PROPOSAL-EXPIRED)

        ;; Check not already voted
        (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: caller })) ERR-ALREADY-VOTED)

        ;; Record the vote
        (map-set votes
            { proposal-id: proposal-id, voter: caller }
            {
                vote: vote-for,
                weight: voter-weight,
                voted-at: stacks-block-height
            }
        )

        ;; Update proposal vote counts
        (map-set proposals proposal-id
            (merge proposal {
                votes-for: (if vote-for
                    (+ (get votes-for proposal) voter-weight)
                    (get votes-for proposal)),
                votes-against: (if vote-for
                    (get votes-against proposal)
                    (+ (get votes-against proposal) voter-weight)),
                total-voters: (+ (get total-voters proposal) u1)
            })
        )

        ;; Update member stats
        (map-set members caller (merge member-data {
            votes-cast: (+ (get votes-cast member-data) u1)
        }))

        (ok true)
    )
)

;; Finalize a proposal after voting period ends
(define-public (finalize-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
            (quorum-votes (/ (* (var-get total-members) INITIAL-TOKEN-GRANT QUORUM-PERCENTAGE) u100))
            (approval-votes (if (> total-votes u0)
                (/ (* (get votes-for proposal) u100) total-votes)
                u0))
        )
        ;; Check voting period has ended
        (asserts! (> stacks-block-height (get end-block proposal)) ERR-VOTING-ACTIVE)

        ;; Check proposal is still active
        (asserts! (is-eq (get status proposal) "active") ERR-PROPOSAL-EXPIRED)

        ;; Determine outcome
        (if (and
                (>= total-votes quorum-votes)
                (>= approval-votes APPROVAL-THRESHOLD))
            ;; Proposal passed
            (begin
                (map-set proposals proposal-id (merge proposal {
                    status: "passed"
                }))
                (ok "passed")
            )
            ;; Proposal failed
            (begin
                (map-set proposals proposal-id (merge proposal {
                    status: "failed"
                }))
                (ok "failed")
            )
        )
    )
)

;; Execute a passed funding proposal
(define-public (execute-funding-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (recipient (unwrap! (get recipient proposal) ERR-NOT-AUTHORIZED))
            (amount (get amount-requested proposal))
        )
        ;; Check proposal passed
        (asserts! (is-eq (get status proposal) "passed") ERR-PROPOSAL-NOT-PASSED)

        ;; Check not already executed
        (asserts! (not (get executed proposal)) ERR-ALREADY-EXECUTED)

        ;; Check sufficient treasury funds
        (asserts! (>= (var-get treasury-balance) amount) ERR-INSUFFICIENT-FUNDS)

        ;; Transfer funds
        (try! (as-contract (stx-transfer? amount tx-sender recipient)))

        ;; Update treasury and proposal
        (var-set treasury-balance (- (var-get treasury-balance) amount))
        (map-set proposals proposal-id (merge proposal {
            executed: true
        }))

        (ok true)
    )
)

;; Contribute to community treasury
(define-public (contribute-to-treasury (amount uint))
    (let
        (
            (caller tx-sender)
        )
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)

        ;; Transfer STX to contract
        (try! (stx-transfer? amount caller (as-contract tx-sender)))

        ;; Update treasury balance
        (var-set treasury-balance (+ (var-get treasury-balance) amount))

        (ok true)
    )
)

;; Delegate voting power to another member
(define-public (delegate-vote (delegate principal))
    (let
        (
            (caller tx-sender)
            (member-data (unwrap! (map-get? members caller) ERR-NOT-MEMBER))
            (delegate-data (unwrap! (map-get? members delegate) ERR-NOT-MEMBER))
            (caller-tokens (ft-get-balance neighbor-token caller))
        )
        ;; Verify both are active members
        (asserts! (get is-active member-data) ERR-NOT-MEMBER)
        (asserts! (get is-active delegate-data) ERR-NOT-MEMBER)

        ;; Record delegation
        (map-set delegations caller delegate)

        ;; Transfer tokens to delegate
        (try! (ft-transfer? neighbor-token caller-tokens caller delegate))

        (ok true)
    )
)

;; Revoke delegation and reclaim tokens
(define-public (revoke-delegation)
    (let
        (
            (caller tx-sender)
            (delegate (unwrap! (map-get? delegations caller) ERR-NOT-AUTHORIZED))
        )
        ;; Transfer tokens back
        (try! (ft-transfer? neighbor-token INITIAL-TOKEN-GRANT delegate caller))

        ;; Remove delegation
        (map-delete delegations caller)

        (ok true)
    )
)

;; Leave the neighborhood governance
(define-public (leave-neighborhood)
    (let
        (
            (caller tx-sender)
            (member-data (unwrap! (map-get? members caller) ERR-NOT-MEMBER))
            (caller-tokens (ft-get-balance neighbor-token caller))
        )
        ;; Burn tokens
        (try! (ft-burn? neighbor-token caller-tokens caller))

        ;; Deactivate membership
        (map-set members caller (merge member-data {
            is-active: false
        }))

        ;; Update total members
        (var-set total-members (- (var-get total-members) u1))

        (ok true)
    )
)

;; Admin: Pause/unpause governance (emergency)
(define-public (set-governance-paused (paused bool))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set governance-paused paused)
        (ok true)
    )
)

;; read only functions

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id)
)

;; Get member details
(define-read-only (get-member (member principal))
    (map-get? members member)
)

;; Get vote details
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get total members
(define-read-only (get-total-members)
    (var-get total-members)
)

;; Get treasury balance
(define-read-only (get-treasury-balance)
    (var-get treasury-balance)
)

;; Get proposal count
(define-read-only (get-proposal-count)
    (var-get proposal-counter)
)

;; Check if address is a member
(define-read-only (is-member (address principal))
    (match (map-get? members address)
        member-data (get is-active member-data)
        false
    )
)

;; Get member's voting power
(define-read-only (get-voting-power (member principal))
    (ft-get-balance neighbor-token member)
)

;; Get governance status
(define-read-only (is-governance-paused)
    (var-get governance-paused)
)

;; Check if proposal can be finalized
(define-read-only (can-finalize-proposal (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal (and
            (is-eq (get status proposal) "active")
            (> stacks-block-height (get end-block proposal)))
        false
    )
)

;; Get delegation for a member
(define-read-only (get-delegation (member principal))
    (map-get? delegations member)
)

;; Calculate if proposal would pass with current votes
(define-read-only (would-proposal-pass (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
        (let
            (
                (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
                (quorum-votes (/ (* (var-get total-members) INITIAL-TOKEN-GRANT QUORUM-PERCENTAGE) u100))
                (approval-votes (if (> total-votes u0)
                    (/ (* (get votes-for proposal) u100) total-votes)
                    u0))
            )
            (and
                (>= total-votes quorum-votes)
                (>= approval-votes APPROVAL-THRESHOLD))
        )
        false
    )
)

;; private functions
;;
