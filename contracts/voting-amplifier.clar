(define-constant ERR_NOT_MEMBER (err u300))
(define-constant ERR_INVALID_MULTIPLIER (err u301))
(define-constant ERR_DECAY_OVERFLOW (err u302))

(define-constant BLOCKS_PER_MONTH u4320)
(define-constant BASE_MULTIPLIER u100)
(define-constant MAX_MULTIPLIER u200)
(define-constant DECAY_RATE u5)

(define-map member-amplifiers
  principal
  {
    base-power: uint,
    multiplier: uint,
    tenure-blocks: uint,
    last-activity: uint,
    participation-count: uint,
    total-amplification: uint
  }
)

(define-map amplifier-snapshots
  { member: principal, snapshot-id: uint }
  { multiplier: uint, captured-at: uint, power-at-snapshot: uint }
)

(define-data-var snapshot-counter uint u0)

(define-private (calculate-tenure-multiplier (tenure-blocks uint))
  (let
    (
      (months-active (/ tenure-blocks BLOCKS_PER_MONTH))
      (bonus-multiplier (if (>= months-active u12) u100
                         (if (>= months-active u6) u50
                          (if (>= months-active u3) u25
                           (if (>= months-active u1) u10 u0)))))
    )
    (+ BASE_MULTIPLIER bonus-multiplier)
  )
)

(define-private (calculate-decay (blocks-inactive uint))
  (let
    (
      (decay-periods (/ blocks-inactive BLOCKS_PER_MONTH))
      (total-decay (* decay-periods DECAY_RATE))
    )
    (if (> total-decay BASE_MULTIPLIER) u0 (- BASE_MULTIPLIER total-decay))
  )
)

(define-public (initialize-amplifier (member principal) (base-voting-power uint))
  (begin
    (map-set member-amplifiers member
      {
        base-power: base-voting-power,
        multiplier: BASE_MULTIPLIER,
        tenure-blocks: u0,
        last-activity: stacks-block-height,
        participation-count: u1,
        total-amplification: base-voting-power
      }
    )
    (ok true)
  )
)

(define-public (record-participation (member principal))
  (let
    (
      (amplifier (unwrap! (map-get? member-amplifiers member) ERR_NOT_MEMBER))
      (blocks-since-join (get tenure-blocks amplifier))
      (new-tenure (+ blocks-since-join (- stacks-block-height (get last-activity amplifier))))
      (new-multiplier (calculate-tenure-multiplier new-tenure))
      (capped-multiplier (if (> new-multiplier MAX_MULTIPLIER) MAX_MULTIPLIER new-multiplier))
    )
    (map-set member-amplifiers member
      (merge amplifier
        {
          multiplier: capped-multiplier,
          tenure-blocks: new-tenure,
          last-activity: stacks-block-height,
          participation-count: (+ (get participation-count amplifier) u1),
          total-amplification: (/ (* (get base-power amplifier) capped-multiplier) u100)
        }
      )
    )
    (ok capped-multiplier)
  )
)

(define-public (apply-decay-check (member principal))
  (let
    (
      (amplifier (unwrap! (map-get? member-amplifiers member) ERR_NOT_MEMBER))
      (blocks-inactive (- stacks-block-height (get last-activity amplifier)))
      (decay-factor (calculate-decay blocks-inactive))
      (adjusted-multiplier (/ (* (get multiplier amplifier) decay-factor) u100))
    )
    (map-set member-amplifiers member
      (merge amplifier
        {
          multiplier: (if (< adjusted-multiplier BASE_MULTIPLIER) BASE_MULTIPLIER adjusted-multiplier),
          total-amplification: (/ (* (get base-power amplifier) adjusted-multiplier) u100)
        }
      )
    )
    (ok adjusted-multiplier)
  )
)

(define-public (capture-snapshot (member principal))
  (let
    (
      (amplifier (unwrap! (map-get? member-amplifiers member) ERR_NOT_MEMBER))
      (snapshot-id (+ (var-get snapshot-counter) u1))
    )
    (var-set snapshot-counter snapshot-id)
    (map-set amplifier-snapshots { member: member, snapshot-id: snapshot-id }
      {
        multiplier: (get multiplier amplifier),
        captured-at: stacks-block-height,
        power-at-snapshot: (get total-amplification amplifier)
      }
    )
    (ok snapshot-id)
  )
)

(define-read-only (get-amplified-power (member principal))
  (match (map-get? member-amplifiers member)
    amplifier (ok (get total-amplification amplifier))
    ERR_NOT_MEMBER
  )
)

(define-read-only (get-member-amplifier (member principal))
  (map-get? member-amplifiers member)
)

(define-read-only (get-snapshot (member principal) (snapshot-id uint))
  (map-get? amplifier-snapshots { member: member, snapshot-id: snapshot-id })
)

(define-read-only (calculate-potential-power (member principal) (additional-tenure uint))
  (match (map-get? member-amplifiers member)
    amplifier
      (let
        (
          (projected-tenure (+ (get tenure-blocks amplifier) additional-tenure))
          (projected-multiplier (calculate-tenure-multiplier projected-tenure))
          (capped (if (> projected-multiplier MAX_MULTIPLIER) MAX_MULTIPLIER projected-multiplier))
        )
        (ok (/ (* (get base-power amplifier) capped) u100))
      )
    ERR_NOT_MEMBER
  )
)
