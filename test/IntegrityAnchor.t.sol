// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IntegrityAnchor} from "../contracts/IntegrityAnchor.sol";

interface Vm {
    function prank(address msgSender) external;
    function warp(uint256 newTimestamp) external;
    function roll(uint256 newHeight) external;
    function expectRevert(bytes calldata revertData) external;
    function expectEmit(
        bool checkTopic1,
        bool checkTopic2,
        bool checkTopic3,
        bool checkData
    ) external;
}

contract IntegrityAnchorTest {
    Vm private constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address private constant OWNER = address(0xA11CE);
    address private constant ANCHORER = address(0xB0B);
    address private constant NEW_ANCHORER = address(0xC0DE);
    address private constant UNAUTHORIZED = address(0xBAD);

    uint64 private constant PERIOD_1 = 20100;
    uint64 private constant PERIOD_2 = 20101;
    bytes32 private constant ROOT_1 = keccak256("saludconecta:period:20100:root");
    bytes32 private constant ROOT_2 = keccak256("saludconecta:period:20101:root");

    IntegrityAnchor private integrityAnchor;

    event RootAnchored(uint64 indexed periodId, bytes32 root, uint64 anchoredAt);
    event AnchorerUpdated(address indexed previousAnchorer, address indexed newAnchorer);

    function setUp() public {
        vm.prank(OWNER);
        integrityAnchor = new IntegrityAnchor(ANCHORER);
    }

    function testConstructorSetsOwnerAndAnchorer() public view {
        require(integrityAnchor.owner() == OWNER, "owner mismatch");
        require(integrityAnchor.anchorer() == ANCHORER, "anchorer mismatch");
    }

    function testConstructorRevertsWhenInitialAnchorerIsZero() public {
        vm.prank(OWNER);
        vm.expectRevert(abi.encodeWithSelector(IntegrityAnchor.InvalidAnchorer.selector));
        new IntegrityAnchor(address(0));
    }

    function testUnanchoredPeriodReturnsZeroAndFalse() public view {
        require(!integrityAnchor.isAnchored(PERIOD_1), "period should not be anchored");
        (bytes32 root, uint64 anchoredAt, uint256 blockNumber) = integrityAnchor.getAnchor(PERIOD_1);
        require(root == bytes32(0), "root should be zero");
        require(anchoredAt == 0, "anchoredAt should be zero");
        require(blockNumber == 0, "blockNumber should be zero");
    }

    function testAnchorSuccess() public {
        uint64 expectedTimestamp = 1_740_000_000;
        uint256 expectedBlock = 42;
        vm.warp(expectedTimestamp);
        vm.roll(expectedBlock);

        vm.prank(ANCHORER);
        integrityAnchor.anchor(PERIOD_1, ROOT_1);

        require(integrityAnchor.isAnchored(PERIOD_1), "period should be anchored");
        (bytes32 root, uint64 anchoredAt, uint256 blockNumber) = integrityAnchor.getAnchor(PERIOD_1);
        require(root == ROOT_1, "stored root mismatch");
        require(anchoredAt == expectedTimestamp, "stored timestamp mismatch");
        require(blockNumber == expectedBlock, "stored blockNumber mismatch");
    }

    function testAnchorMultiplePeriodsIndependently() public {
        vm.warp(1_740_000_000);
        vm.roll(100);
        vm.prank(ANCHORER);
        integrityAnchor.anchor(PERIOD_1, ROOT_1);

        vm.warp(1_740_086_400);
        vm.roll(200);
        vm.prank(ANCHORER);
        integrityAnchor.anchor(PERIOD_2, ROOT_2);

        (bytes32 root1, uint64 ts1, uint256 blk1) = integrityAnchor.getAnchor(PERIOD_1);
        (bytes32 root2, uint64 ts2, uint256 blk2) = integrityAnchor.getAnchor(PERIOD_2);

        require(root1 == ROOT_1 && ts1 == 1_740_000_000 && blk1 == 100, "period 1 mismatch");
        require(root2 == ROOT_2 && ts2 == 1_740_086_400 && blk2 == 200, "period 2 mismatch");
    }

    function testAnchorEmitsRootAnchoredEvent() public {
        uint64 expectedTimestamp = 1_740_000_123;
        vm.warp(expectedTimestamp);

        vm.expectEmit(true, false, false, true);
        emit RootAnchored(PERIOD_1, ROOT_1, expectedTimestamp);

        vm.prank(ANCHORER);
        integrityAnchor.anchor(PERIOD_1, ROOT_1);
    }

    function testAnchorRevertsWhenPeriodAlreadyAnchored() public {
        vm.prank(ANCHORER);
        integrityAnchor.anchor(PERIOD_1, ROOT_1);

        vm.prank(ANCHORER);
        vm.expectRevert(
            abi.encodeWithSelector(IntegrityAnchor.PeriodAlreadyAnchored.selector, PERIOD_1)
        );
        integrityAnchor.anchor(PERIOD_1, ROOT_2);
    }

    function testAnchorRevertsWhenRootIsZero() public {
        vm.prank(ANCHORER);
        vm.expectRevert(abi.encodeWithSelector(IntegrityAnchor.InvalidRoot.selector));
        integrityAnchor.anchor(PERIOD_1, bytes32(0));
    }

    function testAnchorRevertsWhenCallerIsNotAnchorer() public {
        vm.prank(UNAUTHORIZED);
        vm.expectRevert(
            abi.encodeWithSelector(IntegrityAnchor.UnauthorizedAnchorer.selector, UNAUTHORIZED)
        );
        integrityAnchor.anchor(PERIOD_1, ROOT_1);
    }

    function testAnchorRevertsWhenCallerIsOwnerButNotAnchorer() public {
        vm.prank(OWNER);
        vm.expectRevert(
            abi.encodeWithSelector(IntegrityAnchor.UnauthorizedAnchorer.selector, OWNER)
        );
        integrityAnchor.anchor(PERIOD_1, ROOT_1);
    }

    function testSetAnchorerRotatesRoleAndEmitsEvent() public {
        vm.expectEmit(true, true, false, true);
        emit AnchorerUpdated(ANCHORER, NEW_ANCHORER);

        vm.prank(OWNER);
        integrityAnchor.setAnchorer(NEW_ANCHORER);

        require(integrityAnchor.anchorer() == NEW_ANCHORER, "anchorer not updated");

        // Old anchorer can no longer anchor
        vm.prank(ANCHORER);
        vm.expectRevert(
            abi.encodeWithSelector(IntegrityAnchor.UnauthorizedAnchorer.selector, ANCHORER)
        );
        integrityAnchor.anchor(PERIOD_1, ROOT_1);

        // New anchorer can anchor
        vm.prank(NEW_ANCHORER);
        integrityAnchor.anchor(PERIOD_1, ROOT_1);
        require(integrityAnchor.isAnchored(PERIOD_1), "new anchorer should succeed");
    }

    function testSetAnchorerRevertsWhenCallerIsNotOwner() public {
        vm.prank(ANCHORER);
        vm.expectRevert(
            abi.encodeWithSelector(IntegrityAnchor.UnauthorizedOwner.selector, ANCHORER)
        );
        integrityAnchor.setAnchorer(NEW_ANCHORER);
    }

    function testSetAnchorerRevertsWhenNewAnchorerIsZero() public {
        vm.prank(OWNER);
        vm.expectRevert(abi.encodeWithSelector(IntegrityAnchor.InvalidAnchorer.selector));
        integrityAnchor.setAnchorer(address(0));
    }
}
