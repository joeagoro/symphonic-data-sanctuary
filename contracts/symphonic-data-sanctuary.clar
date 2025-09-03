;; symphonic-data-sanctuary
;; Engineered with Clarity for maximum security and transparency in musical content governance

(define-constant PROTOCOL_MASTER tx-sender)
(define-constant INVALID_CREDENTIALS_ERROR (err u305))
(define-constant UNAUTHORIZED_OPERATION_ERROR (err u306))
(define-constant ADMIN_ACCESS_REQUIRED_ERROR (err u307))
(define-constant OPERATION_FORBIDDEN_ERROR (err u308))
(define-constant DUPLICATE_ENTRY_ERROR (err u302))
(define-constant NAMING_VIOLATION_ERROR (err u303))
(define-constant SIZE_LIMIT_ERROR (err u304))
(define-constant RESOURCE_MISSING_ERROR (err u301))

(define-data-var sonic_artifact_registry_index uint u0)
(define-data-var thematic_collection_registry_index uint u0)

(define-map sonic_artifact_registry
    {sonic_id: uint}
    {
        composition_title: (string-ascii 64),
        artist_identifier: (string-ascii 32),
        rights_holder: principal,
        playback_duration: uint,
        genesis_timestamp: uint,
        musical_category: (string-ascii 32),
        descriptive_markers: (list 8 (string-ascii 24))
    }
)

(define-map user_access_matrix
    {sonic_id: uint, accessor: principal}
    {permission_granted: bool}
)

(define-map curator_sonic_collections
    {collection_owner: principal, collection_index: uint, sonic_id: uint}
    {
        integration_timestamp: uint,
        sequence_position: uint
    }
)

(define-map access_grant_ledger
    {sonic_id: uint, permission_grantor: principal, permission_recipient: principal}
    {
        authorization_timestamp: uint,
        revocation_timestamp: uint,
        current_status: bool
    }
)

(define-map sonic_evaluation_records
    {sonic_id: uint, evaluator: principal}
    {
        quality_score: uint,
        evaluation_commentary: (optional (string-ascii 256)),
        last_update_timestamp: uint,
        initial_evaluation_timestamp: uint
    }
)

(define-map evaluation_summary_data
    {sonic_id: uint}
    {
        evaluation_count: uint,
        most_recent_evaluation_timestamp: uint
    }
)

(define-map collection_owner_indices
    {collection_owner: principal}
    {most_recent_collection_index: uint}
)

(define-map personal_sonic_galleries
    {collection_owner: principal, collection_index: uint}
    {
        gallery_title: (string-ascii 64),
        gallery_summary: (string-ascii 128),
        establishment_timestamp: uint,
        last_modification_timestamp: uint,
        contained_sonic_count: uint,
        public_visibility: bool
    }
)

(define-map thematic_showcase_registry
    {showcase_identifier: uint}
    {
        showcase_title: (string-ascii 64),
        showcase_description: (string-ascii 256),
        showcase_creator: principal,
        thematic_category: (string-ascii 32),
        creation_timestamp: uint,
        modification_timestamp: uint,
        included_sonic_count: uint,
        open_contribution_policy: bool
    }
)

(define-map showcase_membership_registry
    {showcase_identifier: uint, member: principal}
    {
        membership_status: bool,
        join_timestamp: uint,
        creator_privilege: bool
    }
)

(define-map showcase_sonic_inventory
    {showcase_identifier: uint, sonic_id: uint}
    {
        contributing_member: principal,
        addition_timestamp: uint
    }
)

(define-private (validate_sonic_existence (sonic_id uint))
    (is-some (map-get? sonic_artifact_registry {sonic_id: sonic_id}))
)

(define-private (confirm_sonic_ownership (sonic_id uint) (accessor principal))
    (match (map-get? sonic_artifact_registry {sonic_id: sonic_id})
        sonic_record (is-eq (get rights_holder sonic_record) accessor)
        false
    )
)

(define-private (extract_sonic_duration (sonic_id uint))
    (default-to u0 
        (get playback_duration 
            (map-get? sonic_artifact_registry {sonic_id: sonic_id})
        )
    )
)

(define-private (verify_marker_validity (marker (string-ascii 24)))
    (and 
        (> (len marker) u0)
        (< (len marker) u25)
    )
)

(define-private (validate_marker_collection (markers (list 8 (string-ascii 24))))
    (and
        (> (len markers) u0)
        (<= (len markers) u8)
        (is-eq (len (filter verify_marker_validity markers)) (len markers))
    )
)

(define-private (retrieve_latest_collection_index (collection_owner principal))
    (get most_recent_collection_index (default-to {most_recent_collection_index: u0} 
        (map-get? collection_owner_indices {collection_owner: collection_owner})))
)

(define-private (format_sonic_identifier (sonic_id uint))
    {sonic_id: sonic_id}
)

(define-private (integrate_sonic_into_showcase (sonic_record {sonic_id: uint}))
    (let
        ((sonic_id (get sonic_id sonic_record)))
        (and 
            (validate_sonic_existence sonic_id)
            (map-insert showcase_sonic_inventory
                {showcase_identifier: (var-get thematic_collection_registry_index), sonic_id: sonic_id}
                {
                    contributing_member: tx-sender,
                    addition_timestamp: block-height
                }
            )
        )
    )
)

(define-public (register_sonic_composition 
        (composition_title (string-ascii 64))
        (artist_identifier (string-ascii 32))
        (playback_duration uint)
        (musical_category (string-ascii 32))
        (descriptive_markers (list 8 (string-ascii 24)))
    )
    (let
        ((fresh_sonic_id (+ (var-get sonic_artifact_registry_index) u1)))

        (asserts! (and (> (len composition_title) u0) (< (len composition_title) u65)) NAMING_VIOLATION_ERROR)
        (asserts! (and (> (len artist_identifier) u0) (< (len artist_identifier) u33)) NAMING_VIOLATION_ERROR)
        (asserts! (and (> playback_duration u0) (< playback_duration u10000)) SIZE_LIMIT_ERROR)
        (asserts! (and (> (len musical_category) u0) (< (len musical_category) u33)) NAMING_VIOLATION_ERROR)
        (asserts! (validate_marker_collection descriptive_markers) NAMING_VIOLATION_ERROR)

        (map-insert sonic_artifact_registry
            {sonic_id: fresh_sonic_id}
            {
                composition_title: composition_title,
                artist_identifier: artist_identifier,
                rights_holder: tx-sender,
                playback_duration: playback_duration,
                genesis_timestamp: block-height,
                musical_category: musical_category,
                descriptive_markers: descriptive_markers
            }
        )

        (map-insert user_access_matrix
            {sonic_id: fresh_sonic_id, accessor: tx-sender}
            {permission_granted: true}
        )

        (var-set sonic_artifact_registry_index fresh_sonic_id)
        (ok fresh_sonic_id)
    )
)

(define-public (execute_ownership_transfer (sonic_id uint) (new_rights_holder principal))
    (let
        ((sonic_record (unwrap! (map-get? sonic_artifact_registry {sonic_id: sonic_id}) RESOURCE_MISSING_ERROR)))

        (asserts! (validate_sonic_existence sonic_id) RESOURCE_MISSING_ERROR)
        (asserts! (is-eq (get rights_holder sonic_record) tx-sender) INVALID_CREDENTIALS_ERROR)

        (map-set sonic_artifact_registry
            {sonic_id: sonic_id}
            (merge sonic_record {rights_holder: new_rights_holder})
        )
        (ok true)
    )
)

(define-public (modify_sonic_metadata 
        (sonic_id uint) 
        (updated_title (string-ascii 64)) 
        (updated_duration uint) 
        (updated_category (string-ascii 32)) 
        (updated_markers (list 8 (string-ascii 24)))
    )
    (let
        ((sonic_record (unwrap! (map-get? sonic_artifact_registry {sonic_id: sonic_id}) RESOURCE_MISSING_ERROR)))

        (asserts! (validate_sonic_existence sonic_id) RESOURCE_MISSING_ERROR)
        (asserts! (is-eq (get rights_holder sonic_record) tx-sender) INVALID_CREDENTIALS_ERROR)
        (asserts! (and (> (len updated_title) u0) (< (len updated_title) u65)) NAMING_VIOLATION_ERROR)
        (asserts! (and (> updated_duration u0) (< updated_duration u10000)) SIZE_LIMIT_ERROR)
        (asserts! (and (> (len updated_category) u0) (< (len updated_category) u33)) NAMING_VIOLATION_ERROR)
        (asserts! (validate_marker_collection updated_markers) NAMING_VIOLATION_ERROR)

        (map-set sonic_artifact_registry
            {sonic_id: sonic_id}
            (merge sonic_record {
                composition_title: updated_title,
                playback_duration: updated_duration,
                musical_category: updated_category,
                descriptive_markers: updated_markers
            })
        )
        (ok true)
    )
)

(define-public (incorporate_sonic_into_gallery 
        (collection_index uint)
        (sonic_id uint)
    )
    (let
        ((gallery_record (unwrap! (map-get? personal_sonic_galleries {collection_owner: tx-sender, collection_index: collection_index}) RESOURCE_MISSING_ERROR))
         (sonic_record (unwrap! (map-get? sonic_artifact_registry {sonic_id: sonic_id}) RESOURCE_MISSING_ERROR))
         (access_permission (default-to {permission_granted: false} (map-get? user_access_matrix {sonic_id: sonic_id, accessor: tx-sender}))))

        (asserts! (validate_sonic_existence sonic_id) RESOURCE_MISSING_ERROR)
        (asserts! (or 
                    (is-eq (get rights_holder sonic_record) tx-sender)
                    (get permission_granted access_permission)
                  ) 
                UNAUTHORIZED_OPERATION_ERROR)

        (asserts! (is-none (map-get? curator_sonic_collections {collection_owner: tx-sender, collection_index: collection_index, sonic_id: sonic_id})) 
                 DUPLICATE_ENTRY_ERROR)

        (ok true)
    )
)

(define-public (authorize_sonic_access 
        (sonic_id uint)
        (access_recipient principal)
    )
    (let
        ((sonic_record (unwrap! (map-get? sonic_artifact_registry {sonic_id: sonic_id}) RESOURCE_MISSING_ERROR)))

        (asserts! (validate_sonic_existence sonic_id) RESOURCE_MISSING_ERROR)
        (asserts! (is-eq (get rights_holder sonic_record) tx-sender) INVALID_CREDENTIALS_ERROR)
        (asserts! (not (is-eq tx-sender access_recipient)) NAMING_VIOLATION_ERROR)

        (asserts! (is-none (map-get? user_access_matrix {sonic_id: sonic_id, accessor: access_recipient})) 
                 DUPLICATE_ENTRY_ERROR)

        (map-insert user_access_matrix
            {sonic_id: sonic_id, accessor: access_recipient}
            {permission_granted: true}
        )

        (map-insert access_grant_ledger
            {sonic_id: sonic_id, permission_grantor: tx-sender, permission_recipient: access_recipient}
            {
                authorization_timestamp: block-height,
                revocation_timestamp: u0,
                current_status: true
            }
        )

        (ok true)
    )
)

(define-public (withdraw_sonic_access 
        (sonic_id uint)
        (access_recipient principal)
    )
    (let
        ((sonic_record (unwrap! (map-get? sonic_artifact_registry {sonic_id: sonic_id}) RESOURCE_MISSING_ERROR))
         (grant_record (unwrap! (map-get? access_grant_ledger {sonic_id: sonic_id, permission_grantor: tx-sender, permission_recipient: access_recipient}) RESOURCE_MISSING_ERROR)))

        (asserts! (validate_sonic_existence sonic_id) RESOURCE_MISSING_ERROR)
        (asserts! (is-eq (get rights_holder sonic_record) tx-sender) INVALID_CREDENTIALS_ERROR)
        (asserts! (get current_status grant_record) UNAUTHORIZED_OPERATION_ERROR)

        (ok true)
    )
)

(define-public (provide_sonic_evaluation 
        (sonic_id uint)
        (quality_score uint)
        (evaluation_commentary (optional (string-ascii 256)))
    )
    (let
        ((sonic_record (unwrap! (map-get? sonic_artifact_registry {sonic_id: sonic_id}) RESOURCE_MISSING_ERROR))
         (access_permission (default-to {permission_granted: false} (map-get? user_access_matrix {sonic_id: sonic_id, accessor: tx-sender})))
         (previous_evaluation (map-get? sonic_evaluation_records {sonic_id: sonic_id, evaluator: tx-sender})))

        (asserts! (validate_sonic_existence sonic_id) RESOURCE_MISSING_ERROR)
        (asserts! (or 
                    (is-eq (get rights_holder sonic_record) tx-sender)
                    (get permission_granted access_permission)
                  ) 
                UNAUTHORIZED_OPERATION_ERROR)
        (asserts! (and (>= quality_score u1) (<= quality_score u5)) NAMING_VIOLATION_ERROR)

        (if (is-some evaluation_commentary)
            (asserts! (and 
                        (> (len (default-to "" evaluation_commentary)) u0) 
                        (< (len (default-to "" evaluation_commentary)) u257)
                      ) 
                    NAMING_VIOLATION_ERROR)
            true
        )

        (if (is-some previous_evaluation)
            (map-set sonic_evaluation_records
                {sonic_id: sonic_id, evaluator: tx-sender}
                {
                    quality_score: quality_score,
                    evaluation_commentary: evaluation_commentary,
                    last_update_timestamp: block-height,
                    initial_evaluation_timestamp: (get initial_evaluation_timestamp (unwrap! previous_evaluation RESOURCE_MISSING_ERROR))
                }
            )
            (map-insert sonic_evaluation_records
                {sonic_id: sonic_id, evaluator: tx-sender}
                {
                    quality_score: quality_score,
                    evaluation_commentary: evaluation_commentary,
                    last_update_timestamp: block-height,
                    initial_evaluation_timestamp: block-height
                }
            )
        )

        (match (map-get? evaluation_summary_data {sonic_id: sonic_id})
            current_metrics (map-set evaluation_summary_data
                {sonic_id: sonic_id}
                (merge current_metrics {
                    evaluation_count: (if (is-some previous_evaluation) 
                                      (get evaluation_count current_metrics) 
                                      (+ (get evaluation_count current_metrics) u1)),
                    most_recent_evaluation_timestamp: block-height
                })
            )
            (map-insert evaluation_summary_data
                {sonic_id: sonic_id}
                {
                    evaluation_count: u1,
                    most_recent_evaluation_timestamp: block-height
                }
            )
        )

        (ok true)
    )
)

(define-public (establish_thematic_showcase
        (showcase_title (string-ascii 64))
        (showcase_description (string-ascii 256))
        (thematic_category (string-ascii 32))
        (foundation_sonic_collection (list 20 uint))
        (open_contribution_policy bool)
    )
    (let
        ((fresh_showcase_identifier (+ (var-get thematic_collection_registry_index) u1))
         (validated_sonic_collection (filter validate_sonic_existence foundation_sonic_collection)))

        (asserts! (and (> (len showcase_title) u0) (< (len showcase_title) u65)) NAMING_VIOLATION_ERROR)
        (asserts! (and (> (len showcase_description) u0) (< (len showcase_description) u257)) NAMING_VIOLATION_ERROR)
        (asserts! (and (> (len thematic_category) u0) (< (len thematic_category) u33)) NAMING_VIOLATION_ERROR)

        (map-insert showcase_membership_registry
            {showcase_identifier: fresh_showcase_identifier, member: tx-sender}
            {
                membership_status: true,
                join_timestamp: block-height,
                creator_privilege: true
            }
        )

        (map integrate_sonic_into_showcase (map format_sonic_identifier validated_sonic_collection))

        (var-set thematic_collection_registry_index fresh_showcase_identifier)

        (ok fresh_showcase_identifier)
    )
)

