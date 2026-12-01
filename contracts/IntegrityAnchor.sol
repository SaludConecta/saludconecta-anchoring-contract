// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title IntegrityAnchor
/// @notice Immutable daily Merkle root anchor for SaludConecta Consent & Traceability integrity evidence.
/// @dev Stores only one bytes32 root hash per UTC day (periodId = Unix epoch days), plus timestamp and block number.
///      Never stores personal data, clinical data, individual event hashes, or salts.
contract IntegrityAnchor {
    struct Anchor {
        bytes32 root;
        uint64 anchoredAt;
        uint192 blockNumber;
    }

    /// @notice Contract owner authorized to rotate the anchorer account.
    address public immutable owner;

    /// @notice Account authorized to submit daily Merkle roots.
    address public anchorer;

    /// @dev Mapping from UTC day (periodId) to its immutable anchor record.
    mapping(uint64 => Anchor) private _anchors;

    /// @notice Emitted when a Merkle root is permanently anchored for a period.
    /// @param periodId UTC day identifier (days since Unix epoch).
    /// @param root Salted Merkle root hash for the period.
    /// @param anchoredAt Block timestamp when the root was anchored.
    event RootAnchored(uint64 indexed periodId, bytes32 root, uint64 anchoredAt);

    /// @notice Emitted when the owner rotates the anchorer account.
    /// @param previousAnchorer Previously authorized anchorer address.
    /// @param newAnchorer Newly authorized anchorer address.
    event AnchorerUpdated(address indexed previousAnchorer, address indexed newAnchorer);

    /// @notice Thrown when a caller other than the anchorer invokes a restricted function.
    error UnauthorizedAnchorer(address caller);

    /// @notice Thrown when a caller other than the owner invokes a restricted function.
    error UnauthorizedOwner(address caller);

    /// @notice Thrown when a zero address is provided as anchorer.
    error InvalidAnchorer();

    /// @notice Thrown when a zero bytes32 root is submitted.
    error InvalidRoot();

    /// @notice Thrown when attempting to anchor a period that has already been anchored.
    error PeriodAlreadyAnchored(uint64 periodId);

    /// @notice Deploys the contract and assigns the deployer as owner and `initialAnchorer` as anchorer.
    /// @param initialAnchorer Address authorized to anchor daily Merkle roots.
    constructor(address initialAnchorer) {
        if (initialAnchorer == address(0)) {
            revert InvalidAnchorer();
        }
        owner = msg.sender;
        anchorer = initialAnchorer;
        emit AnchorerUpdated(address(0), initialAnchorer);
    }

    /// @notice Anchors a Merkle root for a given UTC day period.
    /// @dev Can only be called by `anchorer`. Once anchored, a period is immutable and cannot be overwritten.
    /// @param periodId UTC day identifier (days since Unix epoch).
    /// @param root Non-zero salted Merkle root hash for the period.
    function anchor(uint64 periodId, bytes32 root) external {
        if (msg.sender != anchorer) {
            revert UnauthorizedAnchorer(msg.sender);
        }
        if (root == bytes32(0)) {
            revert InvalidRoot();
        }
        if (_anchors[periodId].root != bytes32(0)) {
            revert PeriodAlreadyAnchored(periodId);
        }

        uint64 anchoredAt = uint64(block.timestamp);
        _anchors[periodId] = Anchor({
            root: root,
            anchoredAt: anchoredAt,
            blockNumber: uint192(block.number)
        });

        emit RootAnchored(periodId, root, anchoredAt);
    }

    /// @notice Returns the anchored root, timestamp, and block number for a period.
    /// @param periodId UTC day identifier (days since Unix epoch).
    /// @return root Anchored Merkle root (bytes32(0) if not anchored).
    /// @return anchoredAt Block timestamp when the period was anchored (0 if not anchored).
    /// @return blockNumber Block number when the period was anchored (0 if not anchored).
    function getAnchor(uint64 periodId)
        external
        view
        returns (bytes32 root, uint64 anchoredAt, uint256 blockNumber)
    {
        Anchor storage record = _anchors[periodId];
        return (record.root, record.anchoredAt, uint256(record.blockNumber));
    }

    /// @notice Checks whether a period has already been anchored.
    /// @param periodId UTC day identifier (days since Unix epoch).
    /// @return True if a non-zero root is recorded for `periodId`, false otherwise.
    function isAnchored(uint64 periodId) external view returns (bool) {
        return _anchors[periodId].root != bytes32(0);
    }

    /// @notice Rotates the anchorer role to a new address.
    /// @dev Can only be called by `owner`.
    /// @param newAnchorer New non-zero address authorized to anchor roots.
    function setAnchorer(address newAnchorer) external {
        if (msg.sender != owner) {
            revert UnauthorizedOwner(msg.sender);
        }
        if (newAnchorer == address(0)) {
            revert InvalidAnchorer();
        }

        address previousAnchorer = anchorer;
        anchorer = newAnchorer;
        emit AnchorerUpdated(previousAnchorer, newAnchorer);
    }
}
