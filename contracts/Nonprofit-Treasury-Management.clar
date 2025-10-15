(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_INVALID_AMOUNT (err u101))
(define-constant ERR_INSUFFICIENT_FUNDS (err u102))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u103))
(define-constant ERR_ALREADY_VOTED (err u104))
(define-constant ERR_VOTING_ENDED (err u105))
(define-constant ERR_MILESTONE_NOT_FOUND (err u106))
(define-constant ERR_MILESTONE_ALREADY_COMPLETED (err u107))
(define-constant ERR_INSUFFICIENT_VOTES (err u108))
(define-constant ERR_INVALID_MILESTONE (err u109))

(define-data-var proposal-counter uint u0)
(define-data-var milestone-counter uint u0)
(define-data-var total-treasury uint u0)

(define-data-var season-counter uint u0)
(define-data-var current-season-end uint u0)

(define-constant MOOD_ECSTATIC u5)
(define-constant MOOD_HAPPY u4)
(define-constant MOOD_CONTENT u3)
(define-constant MOOD_ANXIOUS u2)
(define-constant MOOD_HANGRY u1)
(define-constant MOOD_SLEEPY u0)

(define-data-var current-mood uint MOOD_CONTENT)
(define-data-var last-mood-update uint u0)
(define-data-var mood-streak uint u0)

(define-map proposals
  uint
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    amount: uint,
    recipient: principal,
    votes-for: uint,
    votes-against: uint,
    voting-end-height: uint,
    executed: bool,
    proposer: principal
  }
)

(define-map milestones
  uint
  {
    proposal-id: uint,
    title: (string-ascii 100),
    description: (string-ascii 300),
    amount: uint,
    completed: bool,
    completion-height: (optional uint),
    required-votes: uint,
    current-votes: uint
  }
)

(define-map votes
  { proposal-id: uint, voter: principal }
  { vote: bool, amount: uint }
)

(define-map milestone-votes
  { milestone-id: uint, voter: principal }
  bool
)

(define-map donors
  principal
  { total-donated: uint, voting-power: uint }
)

(define-map dao-members
  principal
  { joined-height: uint, is-active: bool }
)

(define-public (donate (amount uint))
  (begin
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set total-treasury (+ (var-get total-treasury) amount))
    (map-set donors tx-sender
      (merge
        (default-to { total-donated: u0, voting-power: u0 } (map-get? donors tx-sender))
        { 
          total-donated: (+ amount (get total-donated (default-to { total-donated: u0, voting-power: u0 } (map-get? donors tx-sender)))),
          voting-power: (+ amount (get voting-power (default-to { total-donated: u0, voting-power: u0 } (map-get? donors tx-sender))))
        }
      )
    )
    (ok amount)
  )
)

(define-public (join-dao)
  (begin
    (map-set dao-members tx-sender
      { joined-height: stacks-block-height, is-active: true }
    )
    (ok true)
  )
)

(define-public (create-proposal (title (string-ascii 100)) (description (string-ascii 500)) (amount uint) (recipient principal))
  (let
    (
      (proposal-id (+ (var-get proposal-counter) u1))
      (voting-period u144)
    )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (<= amount (var-get total-treasury)) ERR_INSUFFICIENT_FUNDS)
    (asserts! (is-dao-member tx-sender) ERR_NOT_AUTHORIZED)
    
    (map-set proposals proposal-id
      {
        title: title,
        description: description,
        amount: amount,
        recipient: recipient,
        votes-for: u0,
        votes-against: u0,
        voting-end-height: (+ stacks-block-height voting-period),
        executed: false,
        proposer: tx-sender
      }
    )
    (var-set proposal-counter proposal-id)
    (ok proposal-id)
  )
)

(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
      (voter-power (get voting-power (default-to { total-donated: u0, voting-power: u0 } (map-get? donors tx-sender))))
    )
    (asserts! (> voter-power u0) ERR_NOT_AUTHORIZED)
    (asserts! (< stacks-block-height (get voting-end-height proposal)) ERR_VOTING_ENDED)
    (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: tx-sender })) ERR_ALREADY_VOTED)
    
    (map-set votes { proposal-id: proposal-id, voter: tx-sender }
      { vote: vote-for, amount: voter-power }
    )
    
    (map-set proposals proposal-id
      (merge proposal
        (if vote-for
          { votes-for: (+ (get votes-for proposal) voter-power), votes-against: (get votes-against proposal) }
          { votes-for: (get votes-for proposal), votes-against: (+ (get votes-against proposal) voter-power) }
        )
      )
    )
    (ok true)
  )
)
(define-public (execute-proposal (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    )
    (asserts! (>= stacks-block-height (get voting-end-height proposal)) ERR_VOTING_ENDED)
    (asserts! (not (get executed proposal)) ERR_NOT_AUTHORIZED)
    (asserts! (> (get votes-for proposal) (get votes-against proposal)) ERR_INSUFFICIENT_VOTES)
    
    (try! (as-contract (stx-transfer? (get amount proposal) tx-sender (get recipient proposal))))
    (var-set total-treasury (- (var-get total-treasury) (get amount proposal)))
    
    (map-set proposals proposal-id
      (merge proposal { executed: true })
    )
    (ok true)
  )
)

(define-public (create-milestone (proposal-id uint) (title (string-ascii 100)) (description (string-ascii 300)) (amount uint))
  (let
    (
      (milestone-id (+ (var-get milestone-counter) u1))
      (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get proposer proposal)) ERR_NOT_AUTHORIZED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (<= amount (get amount proposal)) ERR_INVALID_AMOUNT)
    
    (map-set milestones milestone-id
      {
        proposal-id: proposal-id,
        title: title,
        description: description,
        amount: amount,
        completed: false,
        completion-height: none,
        required-votes: (/ (var-get total-treasury) u10),
        current-votes: u0
      }
    )
    (var-set milestone-counter milestone-id)
    (ok milestone-id)
  )
)

(define-public (vote-milestone-completion (milestone-id uint))
  (let
    (
      (milestone (unwrap! (map-get? milestones milestone-id) ERR_MILESTONE_NOT_FOUND))
      (voter-power (get voting-power (default-to { total-donated: u0, voting-power: u0 } (map-get? donors tx-sender))))
    )
    (asserts! (> voter-power u0) ERR_NOT_AUTHORIZED)
    (asserts! (not (get completed milestone)) ERR_MILESTONE_ALREADY_COMPLETED)
    (asserts! (is-none (map-get? milestone-votes { milestone-id: milestone-id, voter: tx-sender })) ERR_ALREADY_VOTED)
    
    (map-set milestone-votes { milestone-id: milestone-id, voter: tx-sender } true)
    
    (let
      (
        (new-votes (+ (get current-votes milestone) voter-power))
      )
      (map-set milestones milestone-id
        (merge milestone { current-votes: new-votes })
      )
      
      (if (>= new-votes (get required-votes milestone))
        (begin
          (map-set milestones milestone-id
            (merge milestone 
              { 
                completed: true, 
                completion-height: (some stacks-block-height),
                current-votes: new-votes
              }
            )
          )
          (ok { completed: true, votes: new-votes })
        )
        (ok { completed: false, votes: new-votes })
      )
    )
  )
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

(define-read-only (get-milestone (milestone-id uint))
  (map-get? milestones milestone-id)
)

(define-read-only (get-donor-info (donor principal))
  (map-get? donors donor)
)

(define-read-only (get-treasury-balance)
  (var-get total-treasury)
)

(define-read-only (get-proposal-count)
  (var-get proposal-counter)
)

(define-read-only (get-milestone-count)
  (var-get milestone-counter)
)

(define-read-only (has-voted (proposal-id uint) (voter principal))
  (is-some (map-get? votes { proposal-id: proposal-id, voter: voter }))
)

(define-read-only (has-voted-milestone (milestone-id uint) (voter principal))
  (is-some (map-get? milestone-votes { milestone-id: milestone-id, voter: voter }))
)

(define-read-only (is-dao-member (member principal))
  (match (map-get? dao-members member)
    member-info (get is-active member-info)
    false
  )
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

(define-public (emergency-pause)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (ok true)
  )
)


(define-map donor-achievements
  principal
  {
    total-seasons: uint,
    highest-rank: uint,
    badges: (list 10 (string-ascii 20)),
    streak-months: uint,
    impact-score: uint
  }
)

(define-map seasonal-leaderboard
  { season: uint, rank: uint }
  { donor: principal, amount: uint, impact-score: uint }
)

(define-map season-stats
  uint
  {
    total-raised: uint,
    participants: uint,
    winner: (optional principal),
    season-start: uint,
    season-end: uint
  }
)

(define-public (start-new-season)
  (let
    (
      (new-season (+ (var-get season-counter) u1))
      (season-duration u4320)
    )
    (asserts! (or (is-eq (var-get season-counter) u0) 
                  (>= stacks-block-height (var-get current-season-end))) ERR_NOT_AUTHORIZED)
    
    (var-set season-counter new-season)
    (var-set current-season-end (+ stacks-block-height season-duration))
    
    (map-set season-stats new-season
      {
        total-raised: u0,
        participants: u0,
        winner: none,
        season-start: stacks-block-height,
        season-end: (+ stacks-block-height season-duration)
      }
    )
    (ok new-season)
  )
)

(define-public (update-impact-score (donor principal) (donation-amount uint))
  (let
    (
      (current-season (var-get season-counter))
      (achievements (default-to 
        { total-seasons: u0, highest-rank: u999, badges: (list), streak-months: u0, impact-score: u0 }
        (map-get? donor-achievements donor)
      ))
      (new-impact (+ (get impact-score achievements) (/ donation-amount u1000)))
    )
    (map-set donor-achievements donor
      (merge achievements { impact-score: new-impact })
    )
    (ok new-impact)
  )
)

(define-public (award-badge (donor principal) (badge (string-ascii 20)))
  (let
    (
      (current-achievements (default-to 
        { total-seasons: u0, highest-rank: u999, badges: (list), streak-months: u0, impact-score: u0 }
        (map-get? donor-achievements donor)
      ))
      (current-badges (get badges current-achievements))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (map-set donor-achievements donor
      (merge current-achievements 
        { badges: (unwrap! (as-max-len? (append current-badges badge) u10) ERR_INVALID_AMOUNT) }
      )
    )
    (ok true)
  )
)

(define-read-only (get-donor-rank (donor principal))
  (get impact-score (default-to 
    { total-seasons: u0, highest-rank: u999, badges: (list), streak-months: u0, impact-score: u0 }
    (map-get? donor-achievements donor)
  ))
)

(define-read-only (get-season-leaderboard (season uint) (rank uint))
  (map-get? seasonal-leaderboard { season: season, rank: rank })
)

(define-read-only (get-current-season)
  (var-get season-counter)
)

(define-read-only (get-donor-achievements (donor principal))
  (map-get? donor-achievements donor)
)

(define-read-only (get-season-stats (season uint))
  (map-get? season-stats season)
)

(define-read-only (is-season-active)
  (< stacks-block-height (var-get current-season-end))
)


(define-map mood-history
  uint
  {
    mood: uint,
    timestamp: uint,
    trigger-event: (string-ascii 50),
    treasury-balance: uint,
    active-proposals: uint
  }
)

(define-data-var mood-history-counter uint u0)

(define-private (calculate-treasury-mood)
  (let
    (
      (balance (var-get total-treasury))
      (proposals-count (var-get proposal-counter))
      (blocks-since-update (- stacks-block-height (var-get last-mood-update)))
      (balance-ratio (if (> balance u0) (/ balance u1000000) u0))
    )
    (if (> blocks-since-update u1000)
      MOOD_SLEEPY
      (if (and (> balance u5000000) (< proposals-count u3))
        MOOD_ECSTATIC
        (if (> balance u2000000)
          MOOD_HAPPY
          (if (> balance u500000)
            MOOD_CONTENT
            (if (and (< balance u100000) (> proposals-count u5))
              MOOD_HANGRY
              MOOD_ANXIOUS
            )
          )
        )
      )
    )
  )
)

(define-private (update-mood (trigger (string-ascii 50)))
  (let
    (
      (new-mood (calculate-treasury-mood))
      (history-id (+ (var-get mood-history-counter) u1))
    )
    (var-set current-mood new-mood)
    (var-set last-mood-update stacks-block-height)
    (var-set mood-history-counter history-id)
    
    (if (is-eq new-mood (var-get current-mood))
      (var-set mood-streak (+ (var-get mood-streak) u1))
      (var-set mood-streak u1)
    )
    
    (map-set mood-history history-id
      {
        mood: new-mood,
        timestamp: stacks-block-height,
        trigger-event: trigger,
        treasury-balance: (var-get total-treasury),
        active-proposals: (var-get proposal-counter)
      }
    )
    new-mood
  )
)

(define-read-only (get-treasury-mood)
  (let
    (
      (current (var-get current-mood))
      (mood-name (if (is-eq current MOOD_ECSTATIC) "Ecstatic"
                   (if (is-eq current MOOD_HAPPY) "Happy"
                    (if (is-eq current MOOD_CONTENT) "Content"
                     (if (is-eq current MOOD_ANXIOUS) "Anxious"
                      (if (is-eq current MOOD_HANGRY) "Hangry"
                       "Sleepy"))))))
    )
    {
      mood-level: current,
      mood-name: mood-name,
      streak: (var-get mood-streak),
      last-update: (var-get last-mood-update)
    }
  )
)

(define-read-only (get-mood-history (history-id uint))
  (map-get? mood-history history-id)
)

(define-read-only (get-latest-mood-entries (count uint))
  (let
    (
      (latest-id (var-get mood-history-counter))
      (start-id (if (> latest-id count) (- latest-id count) u1))
    )
    {
      total-entries: latest-id,
      showing-from: start-id,
      current-mood: (get-treasury-mood)
    }
  )
)