import Darwin
import Foundation

public enum ProcessActionError: LocalizedError, Sendable {
    case protectedPID(Int32)
    case failed(pid: Int32, errnoCode: Int32)

    public var errorDescription: String? {
        switch self {
        case .protectedPID(let pid):
            "Refusing to terminate protected process PID \(pid)."
        case .failed(let pid, let code):
            "Failed to signal PID \(pid): \(String(cString: strerror(code))) (errno \(code))."
        }
    }
}

public enum ProcessController {
    /// Gracefully terminates a process (`SIGTERM`), or force-kills (`SIGKILL`) if `force == true`.
    public static func terminate(pid: Int32, force: Bool = false) throws {
        guard pid > 1, pid != getpid() else {
            throw ProcessActionError.protectedPID(pid)
        }
        let sig = force ? SIGKILL : SIGTERM
        if kill(pid, sig) != 0 {
            throw ProcessActionError.failed(pid: pid, errnoCode: errno)
        }
    }

    /// Suspends (freezes) a user-owned process via `SIGSTOP` without destroying its state.
    public static func suspend(pid: Int32) throws {
        guard pid > 1, pid != getpid() else {
            throw ProcessActionError.protectedPID(pid)
        }
        if kill(pid, SIGSTOP) != 0 {
            throw ProcessActionError.failed(pid: pid, errnoCode: errno)
        }
    }

    /// Resumes (thaws) a suspended process via `SIGCONT`.
    public static func resume(pid: Int32) throws {
        guard pid > 1, pid != getpid() else {
            throw ProcessActionError.protectedPID(pid)
        }
        if kill(pid, SIGCONT) != 0 {
            throw ProcessActionError.failed(pid: pid, errnoCode: errno)
        }
    }

    /// Suspends an explicit list of PIDs.
    public static func suspendPIDs(_ pids: [Int32]) -> [Error] {
        var errors: [Error] = []
        var seen = Set<Int32>()
        for pid in pids where seen.insert(pid).inserted {
            do {
                try suspend(pid: pid)
            } catch {
                errors.append(error)
            }
        }
        return errors
    }

    /// Resumes an explicit list of PIDs.
    public static func resumePIDs(_ pids: [Int32]) -> [Error] {
        var errors: [Error] = []
        var seen = Set<Int32>()
        for pid in pids where seen.insert(pid).inserted {
            do {
                try resume(pid: pid)
            } catch {
                errors.append(error)
            }
        }
        return errors
    }

    /// Terminates an explicit list of PIDs in order (pass descendants before parents for clean tree shutdown).
    public static func terminatePIDs(_ pids: [Int32], force: Bool = false) -> [Error] {
        var errors: [Error] = []
        var seen = Set<Int32>()
        for pid in pids where seen.insert(pid).inserted {
            do {
                try terminate(pid: pid, force: force)
            } catch {
                errors.append(error)
            }
        }
        return errors
    }

    /// Terminates an entire agent session (optionally spawned children only).
    public static func terminateSession(
        _ session: AgentSessionSummary,
        includeAgentCore: Bool,
        force: Bool = false
    ) -> [Error] {
        var errors: [Error] = []
        for child in session.spawnedProcesses {
            do {
                try terminate(pid: child.pid, force: force)
            } catch {
                errors.append(error)
            }
        }
        if includeAgentCore, let core = session.selfProcess {
            do {
                try terminate(pid: core.pid, force: force)
            } catch {
                errors.append(error)
            }
        }
        return errors
    }
}
