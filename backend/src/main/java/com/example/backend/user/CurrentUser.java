package com.example.backend.user;

import com.example.backend.common.AuthException;
import com.example.backend.common.exception.ForbiddenException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

import java.security.Principal;

@Component
public class CurrentUser {

    private final UserRepository users;

    public CurrentUser(UserRepository users) {
        this.users = users;
    }

    public User require(Principal principal) {
        if (principal == null || principal.getName() == null || principal.getName().isBlank()) {
            throw unauthenticated();
        }
        return users.findByIdentifier(principal.getName()).orElseThrow(this::unauthenticated);
    }

    public Integer requireId(Principal principal) {
        return require(principal).getId();
    }

    public void assertOwner(Integer ownerId, Integer currentUserId, String message) {
        if (ownerId == null || currentUserId == null || !ownerId.equals(currentUserId)) {
            throw new ForbiddenException(message);
        }
    }

    public void assertOwner(User owner, Integer currentUserId, String message) {
        assertOwner(owner == null ? null : owner.getId(), currentUserId, message);
    }

    private AuthException unauthenticated() {
        return new AuthException(HttpStatus.UNAUTHORIZED, "Bạn cần đăng nhập.");
    }
}
