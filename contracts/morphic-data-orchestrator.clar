;; morphic-data-orchestrator: comprehensive digital asset orchestration framework

;; Global state management infrastructure
(define-data-var compilation-counter-state uint u0)
(define-data-var nexus-registry-counter uint u0)

;; System authority and error handling definitions
(define-constant NEXUS-SUPREME-AUTHORITY tx-sender)
(define-constant ERROR-MALFORMED-INPUT (err u303))
(define-constant ERROR-RANGE-EXCEEDED (err u304))
(define-constant ERROR-ACCESS-REJECTED (err u305))
(define-constant ERROR-PRIVILEGE-INSUFFICIENT (err u306))
(define-constant ERROR-ADMIN-RIGHTS-REQUIRED (err u307))
(define-constant ERROR-FORBIDDEN-ACTION (err u308))
(define-constant ERROR-RESOURCE-NOT-FOUND (err u301))
(define-constant ERROR-ENTRY-ALREADY-EXISTS (err u302))

;; Rating and feedback mechanism storage
(define-map feedback-repository
    {target-resource: uint, reviewer-principal: principal}
    {
        rating-value: uint,
        textual-feedback: (optional (string-ascii 256)),
        submission-timestamp: uint,
        original-submission-time: uint
    }
)

;; Aggregated rating statistics tracking
(define-map rating-aggregates
    {target-resource: uint}
    {
        review-count: uint,
        latest-review-time: uint
    }
)

;; Core resource metadata storage architecture
(define-map resource-information-vault
    {resource-id: uint}
    {
        title-label: (string-ascii 64),
        creator-name: (string-ascii 32),
        ownership-principal: principal,
        duration-value: uint,
        creation-block: uint,
        classification-tag: (string-ascii 32),
        tag-collection: (list 8 (string-ascii 24))
    }
)

;; Permission and access control mechanisms
(define-map permission-matrix
    {resource-id: uint, permitted-user: principal}
    {granted-access: bool}
)

;; Access transaction historical records
(define-map access-history-ledger
    {resource-id: uint, permission-grantor: principal, permission-recipient: principal}
    {
        authorization-block: uint,
        termination-block: uint,
        status-active: bool
    }
)

;; Thematic collection management structures
(define-map thematic-group-registry
    {group-id: uint}
    {
        group-name: (string-ascii 64),
        description-text: (string-ascii 256),
        group-administrator: principal,
        theme-category: (string-ascii 32),
        creation-block: uint,
        last-update-time: uint,
        member-resource-count: uint,
        open-contribution-policy: bool
    }
)

;; Collection participation tracking system
(define-map group-participation-records
    {group-id: uint, participant-principal: principal}
    {
        active-membership: bool,
        join-block-height: uint,
        is-admin-role: bool
    }
)

;; Resource-collection relationship mappings
(define-map group-resource-connections
    {group-id: uint, resource-id: uint}
    {
        contributor-principal: principal,
        addition-block: uint
    }
)

;; Personal collection management framework
(define-map personal-collection-database
    {owner-principal: principal, collection-index: uint}
    {
        collection-name: (string-ascii 64),
        description-brief: (string-ascii 128),
        creation-time: uint,
        modification-time: uint,
        contained-resources: uint,
        public-visibility: bool
    }
)

;; Personal collection resource associations
(define-map personal-resource-links
    {owner-principal: principal, collection-index: uint, resource-id: uint}
    {
        added-timestamp: uint,
        ordering-index: uint
    }
)

;; User collection indexing system
(define-map user-collection-indices
    {owner-principal: principal}
    {next-collection-index: uint}
)

;; Resource existence validation utility
(define-private (validate-resource-exists (resource-id uint))
    (is-some (map-get? resource-information-vault {resource-id: resource-id}))
)

;; Duration parameter extraction function
(define-private (get-resource-duration (resource-id uint))
    (default-to u0 
        (get duration-value 
            (map-get? resource-information-vault {resource-id: resource-id})
        )
    )
)

;; Single tag format validation
(define-private (is-valid-tag (tag-string (string-ascii 24)))
    (and 
        (> (len tag-string) u0)
        (< (len tag-string) u25)
    )
)

;; Complete tag list validation procedure
(define-private (validate-tag-list (tag-array (list 8 (string-ascii 24))))
    (and
        (> (len tag-array) u0)
        (<= (len tag-array) u8)
        (is-eq (len (filter is-valid-tag tag-array)) (len tag-array))
    )
)

;; Ownership verification utility
(define-private (verify-resource-ownership (resource-id uint) (potential-owner principal))
    (match (map-get? resource-information-vault {resource-id: resource-id})
        resource-data (is-eq (get ownership-principal resource-data) potential-owner)
        false
    )
)

;; Next collection index determination
(define-private (get-next-user-collection-index (user-principal principal))
    (get next-collection-index (default-to {next-collection-index: u0} 
        (map-get? user-collection-indices {owner-principal: user-principal})))
)

;; Primary resource registration interface
(define-public (create-new-resource 
        (title-label (string-ascii 64))
        (creator-name (string-ascii 32))
        (duration-value uint)
        (classification-tag (string-ascii 32))
        (tag-collection (list 8 (string-ascii 24)))
    )
    (let
        ((new-resource-id (+ (var-get nexus-registry-counter) u1)))

        ;; Input parameter validation procedures
        (asserts! (and (> (len title-label) u0) (< (len title-label) u65)) ERROR-MALFORMED-INPUT)
        (asserts! (and (> (len creator-name) u0) (< (len creator-name) u33)) ERROR-MALFORMED-INPUT)
        (asserts! (and (> duration-value u0) (< duration-value u10000)) ERROR-RANGE-EXCEEDED)
        (asserts! (and (> (len classification-tag) u0) (< (len classification-tag) u33)) ERROR-MALFORMED-INPUT)
        (asserts! (validate-tag-list tag-collection) ERROR-MALFORMED-INPUT)

        ;; Resource record insertion procedure
        (map-insert resource-information-vault
            {resource-id: new-resource-id}
            {
                title-label: title-label,
                creator-name: creator-name,
                ownership-principal: tx-sender,
                duration-value: duration-value,
                creation-block: block-height,
                classification-tag: classification-tag,
                tag-collection: tag-collection
            }
        )

        ;; Initial permission establishment
        (map-insert permission-matrix
            {resource-id: new-resource-id, permitted-user: tx-sender}
            {granted-access: true}
        )

        ;; Global counter increment
        (var-set nexus-registry-counter new-resource-id)
        (ok new-resource-id)
    )
)

;; Resource ownership transfer mechanism
(define-public (transfer-resource-ownership (resource-id uint) (new-owner-principal principal))
    (let
        ((resource-data (unwrap! (map-get? resource-information-vault {resource-id: resource-id}) ERROR-RESOURCE-NOT-FOUND)))

        ;; Validation and authorization checks
        (asserts! (validate-resource-exists resource-id) ERROR-RESOURCE-NOT-FOUND)
        (asserts! (is-eq (get ownership-principal resource-data) tx-sender) ERROR-ACCESS-REJECTED)

        ;; Ownership transfer execution
        (map-set resource-information-vault
            {resource-id: resource-id}
            (merge resource-data {ownership-principal: new-owner-principal})
        )
        (ok true)
    )
)

;; Resource metadata modification interface
(define-public (update-resource-properties 
        (resource-id uint) 
        (new-title (string-ascii 64)) 
        (new-duration uint) 
        (new-classification (string-ascii 32)) 
        (new-tags (list 8 (string-ascii 24)))
    )
    (let
        ((resource-data (unwrap! (map-get? resource-information-vault {resource-id: resource-id}) ERROR-RESOURCE-NOT-FOUND)))

        ;; Authorization and parameter validation
        (asserts! (validate-resource-exists resource-id) ERROR-RESOURCE-NOT-FOUND)
        (asserts! (is-eq (get ownership-principal resource-data) tx-sender) ERROR-ACCESS-REJECTED)
        (asserts! (and (> (len new-title) u0) (< (len new-title) u65)) ERROR-MALFORMED-INPUT)
        (asserts! (and (> new-duration u0) (< new-duration u10000)) ERROR-RANGE-EXCEEDED)
        (asserts! (and (> (len new-classification) u0) (< (len new-classification) u33)) ERROR-MALFORMED-INPUT)
        (asserts! (validate-tag-list new-tags) ERROR-MALFORMED-INPUT)

        ;; Metadata update execution
        (map-set resource-information-vault
            {resource-id: resource-id}
            (merge resource-data {
                title-label: new-title,
                duration-value: new-duration,
                classification-tag: new-classification,
                tag-collection: new-tags
            })
        )
        (ok true)
    )
)

;; Resource deletion procedure
(define-public (remove-resource-from-nexus (resource-id uint))
    (let
        ((resource-data (unwrap! (map-get? resource-information-vault {resource-id: resource-id}) ERROR-RESOURCE-NOT-FOUND)))

        ;; Authorization verification
        (asserts! (validate-resource-exists resource-id) ERROR-RESOURCE-NOT-FOUND)
        (asserts! (is-eq (get ownership-principal resource-data) tx-sender) ERROR-ACCESS-REJECTED)

        ;; Resource removal execution
        (map-delete resource-information-vault {resource-id: resource-id})
        (map-delete permission-matrix {resource-id: resource-id, permitted-user: tx-sender})
        (ok true)
    )
)

;; Access permission granting mechanism
(define-public (grant-resource-access 
        (resource-id uint)
        (recipient-principal principal)
    )
    (let
        ((resource-data (unwrap! (map-get? resource-information-vault {resource-id: resource-id}) ERROR-RESOURCE-NOT-FOUND)))

        ;; Validation and authorization procedures
        (asserts! (validate-resource-exists resource-id) ERROR-RESOURCE-NOT-FOUND)
        (asserts! (is-eq (get ownership-principal resource-data) tx-sender) ERROR-ACCESS-REJECTED)
        (asserts! (not (is-eq tx-sender recipient-principal)) ERROR-MALFORMED-INPUT)

        ;; Duplicate permission prevention
        (asserts! (is-none (map-get? permission-matrix {resource-id: resource-id, permitted-user: recipient-principal})) 
                 ERROR-ENTRY-ALREADY-EXISTS)

        ;; Permission record creation
        (map-insert permission-matrix
            {resource-id: resource-id, permitted-user: recipient-principal}
            {granted-access: true}
        )

        ;; Historical record maintenance
        (map-insert access-history-ledger
            {resource-id: resource-id, permission-grantor: tx-sender, permission-recipient: recipient-principal}
            {
                authorization-block: block-height,
                termination-block: u0,
                status-active: true
            }
        )

        (ok true)
    )
)

;; Access permission revocation mechanism
(define-public (revoke-resource-access 
        (resource-id uint)
        (target-principal principal)
    )
    (let
        ((resource-data (unwrap! (map-get? resource-information-vault {resource-id: resource-id}) ERROR-RESOURCE-NOT-FOUND))
         (access-record (unwrap! (map-get? access-history-ledger {resource-id: resource-id, permission-grantor: tx-sender, permission-recipient: target-principal}) ERROR-RESOURCE-NOT-FOUND)))

        ;; Authorization and status validation
        (asserts! (validate-resource-exists resource-id) ERROR-RESOURCE-NOT-FOUND)
        (asserts! (is-eq (get ownership-principal resource-data) tx-sender) ERROR-ACCESS-REJECTED)
        (asserts! (get status-active access-record) ERROR-PRIVILEGE-INSUFFICIENT)

        (ok true)
    )
)

;; Personal collection integration function
(define-public (add-to-personal-collection 
        (collection-index uint)
        (resource-id uint)
    )
    (let
        ((collection-data (unwrap! (map-get? personal-collection-database {owner-principal: tx-sender, collection-index: collection-index}) ERROR-RESOURCE-NOT-FOUND))
         (resource-data (unwrap! (map-get? resource-information-vault {resource-id: resource-id}) ERROR-RESOURCE-NOT-FOUND))
         (user-permission (default-to {granted-access: false} (map-get? permission-matrix {resource-id: resource-id, permitted-user: tx-sender}))))

        ;; Comprehensive validation procedures
        (asserts! (validate-resource-exists resource-id) ERROR-RESOURCE-NOT-FOUND)
        (asserts! (or 
                    (is-eq (get ownership-principal resource-data) tx-sender)
                    (get granted-access user-permission)
                  ) 
                ERROR-PRIVILEGE-INSUFFICIENT)

        ;; Duplicate entry prevention
        (asserts! (is-none (map-get? personal-resource-links {owner-principal: tx-sender, collection-index: collection-index, resource-id: resource-id})) 
                 ERROR-ENTRY-ALREADY-EXISTS)

        (ok true)
    )
)

;; Resource evaluation submission interface
(define-public (submit-resource-review 
        (resource-id uint)
        (rating-score uint)
        (review-text (optional (string-ascii 256)))
    )
    (let
        ((resource-data (unwrap! (map-get? resource-information-vault {resource-id: resource-id}) ERROR-RESOURCE-NOT-FOUND))
         (user-permission (default-to {granted-access: false} (map-get? permission-matrix {resource-id: resource-id, permitted-user: tx-sender})))
         (previous-review (map-get? feedback-repository {target-resource: resource-id, reviewer-principal: tx-sender})))

        ;; Access and parameter validation
        (asserts! (validate-resource-exists resource-id) ERROR-RESOURCE-NOT-FOUND)
        (asserts! (or 
                    (is-eq (get ownership-principal resource-data) tx-sender)
                    (get granted-access user-permission)
                  ) 
                ERROR-PRIVILEGE-INSUFFICIENT)
        (asserts! (and (>= rating-score u1) (<= rating-score u5)) ERROR-MALFORMED-INPUT)

        ;; Review text validation if provided
        (if (is-some review-text)
            (asserts! (and 
                        (> (len (default-to "" review-text)) u0) 
                        (< (len (default-to "" review-text)) u257)
                      ) 
                    ERROR-MALFORMED-INPUT)
            true
        )

        ;; Review record management
        (if (is-some previous-review)
            ;; Update existing review
            (map-set feedback-repository
                {target-resource: resource-id, reviewer-principal: tx-sender}
                {
                    rating-value: rating-score,
                    textual-feedback: review-text,
                    submission-timestamp: block-height,
                    original-submission-time: (get original-submission-time (unwrap! previous-review ERROR-RESOURCE-NOT-FOUND))
                }
            )
            ;; Create new review
            (map-insert feedback-repository
                {target-resource: resource-id, reviewer-principal: tx-sender}
                {
                    rating-value: rating-score,
                    textual-feedback: review-text,
                    submission-timestamp: block-height,
                    original-submission-time: block-height
                }
            )
        )

        ;; Statistical data updates
        (match (map-get? rating-aggregates {target-resource: resource-id})
            existing-stats (map-set rating-aggregates
                {target-resource: resource-id}
                (merge existing-stats {
                    review-count: (if (is-some previous-review) 
                                      (get review-count existing-stats) 
                                      (+ (get review-count existing-stats) u1)),
                    latest-review-time: block-height
                })
            )
            (map-insert rating-aggregates
                {target-resource: resource-id}
                {
                    review-count: u1,
                    latest-review-time: block-height
                }
            )
        )

        (ok true)
    )
)

;; Resource information query interface
(define-read-only (get-resource-details (resource-id uint))
    (map-get? resource-information-vault {resource-id: resource-id})
)

;; Permission status verification function
(define-read-only (check-access-permission (resource-id uint) (user-principal principal))
    (default-to {granted-access: false} 
        (map-get? permission-matrix {resource-id: resource-id, permitted-user: user-principal})
    )
)

;; Rating statistics query function
(define-read-only (get-rating-summary (resource-id uint))
    (map-get? rating-aggregates {target-resource: resource-id})
)

;; Individual review query function
(define-read-only (get-user-review (resource-id uint) (reviewer-principal principal))
    (map-get? feedback-repository {target-resource: resource-id, reviewer-principal: reviewer-principal})
)

;; System statistics query interface
(define-read-only (get-nexus-statistics)
    {
        registered-resources-total: (var-get nexus-registry-counter),
        thematic-collections-total: (var-get compilation-counter-state)
    }
)

