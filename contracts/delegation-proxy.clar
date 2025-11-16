(define-constant ERR_NO_DELEGATION (err u400))
(define-constant ERR_DELEGATION_EXPIRED (err u401))
(define-constant ERR_INVALID_DURATION (err u402))
(define-constant ERR_SELF_DELEGATION (err u403))

(define-constant MAX_DELEGATION_BLOCKS u52560)
(define-constant MIN_DELEGATION_BLOCKS u144)

(define-map active-delegations
  principal
  {
    delegate-to: principal,
    delegated-power: uint,
    expires-at: uint,
    created-at: uint
  }
)

(define-map delegate-aggregates
  principal
  {
    total-delegated-power: uint,
    delegator-count: uint,
    last-updated: uint
  }
)

(define-map delegation-history
  { delegator: principal, history-id: uint }
  {
    delegate: principal,
    power: uint,
    start-block: uint,
    end-block: uint
  }
)

(define-data-var history-counter uint u0)

(define-public (delegate-voting-power (delegate principal) (voting-power uint) (duration-blocks uint))
  (let
    (
      (expiration (+ stacks-block-height duration-blocks))
      (history-id (+ (var-get history-counter) u1))
    )
    (asserts! (not (is-eq tx-sender delegate)) ERR_SELF_DELEGATION)
    (asserts! (and (>= duration-blocks MIN_DELEGATION_BLOCKS) (<= duration-blocks MAX_DELEGATION_BLOCKS)) ERR_INVALID_DURATION)
    
    (map-set active-delegations tx-sender
      {
        delegate-to: delegate,
        delegated-power: voting-power,
        expires-at: expiration,
        created-at: stacks-block-height
      }
    )
    
    (let
      (
        (current-aggregate (default-to { total-delegated-power: u0, delegator-count: u0, last-updated: u0 } 
                                       (map-get? delegate-aggregates delegate)))
      )
      (map-set delegate-aggregates delegate
        {
          total-delegated-power: (+ (get total-delegated-power current-aggregate) voting-power),
          delegator-count: (+ (get delegator-count current-aggregate) u1),
          last-updated: stacks-block-height
        }
      )
    )
    
    (var-set history-counter history-id)
    (map-set delegation-history { delegator: tx-sender, history-id: history-id }
      { delegate: delegate, power: voting-power, start-block: stacks-block-height, end-block: expiration }
    )
    (ok expiration)
  )
)

(define-public (revoke-delegation)
  (let
    (
      (delegation (unwrap! (map-get? active-delegations tx-sender) ERR_NO_DELEGATION))
      (delegate (get delegate-to delegation))
      (power (get delegated-power delegation))
      (aggregate (unwrap-panic (map-get? delegate-aggregates delegate)))
    )
    (map-delete active-delegations tx-sender)
    (map-set delegate-aggregates delegate
      {
        total-delegated-power: (- (get total-delegated-power aggregate) power),
        delegator-count: (- (get delegator-count aggregate) u1),
        last-updated: stacks-block-height
      }
    )
    (ok true)
  )
)

(define-read-only (get-effective-voting-power (voter principal))
  (match (map-get? active-delegations voter)
    delegation
      (if (> stacks-block-height (get expires-at delegation))
        (ok u0)
        (ok (get delegated-power delegation))
      )
    (ok u0)
  )
)

(define-read-only (get-delegate-power (delegate principal))
  (match (map-get? delegate-aggregates delegate)
    aggregate (ok (get total-delegated-power aggregate))
    (ok u0)
  )
)

(define-read-only (get-delegation-status (delegator principal))
  (match (map-get? active-delegations delegator)
    delegation
      (ok {
        is-active: (< stacks-block-height (get expires-at delegation)),
        delegate: (get delegate-to delegation),
        power: (get delegated-power delegation),
        expires-at: (get expires-at delegation),
        blocks-remaining: (if (> (get expires-at delegation) stacks-block-height)
                            (- (get expires-at delegation) stacks-block-height)
                            u0)
      })
    ERR_NO_DELEGATION
  )
)

(define-read-only (get-delegation-history (delegator principal) (history-id uint))
  (map-get? delegation-history { delegator: delegator, history-id: history-id })
)
